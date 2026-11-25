import Foundation
import Network
import PeerLink

/// Reaches a paired Mac for a session: first at the endpoint that reached it last time, then at
/// each endpoint Bonjour sees. They all share one name (this Mac's own listener among them), so
/// which Mac answered is decided by its key: a session connection lets only the paired Mac's
/// pinned key in (NetworkPeerChannel for `.session`), and any other endpoint fails and is passed.
@MainActor
public final class PeerDialer {
    /// How long a dial waits for Bonjour's first list of the Macs nearby.
    static let browseTime: Duration = .seconds(2)

    private let peers: @MainActor () -> [PairedPeer]
    private let browse: @MainActor () -> AsyncThrowingStream<[NWEndpoint], any Error>
    private let connect: @MainActor (NWEndpoint, PairedPeer) async throws -> any PeerChannel
    /// The endpoint each Mac was last reached at, by device id.
    private var lastWorked: [String: NWEndpoint] = [:]

    /// - peers: the paired Macs (none while 「ほかの Mac とつなぐ」 is off).
    /// - browse: the endpoints Bonjour finds (PeerBrowser).
    /// - connect: opens a session connection to the Mac at an endpoint.
    init(
        peers: @escaping @MainActor () -> [PairedPeer], browse: @escaping @MainActor () -> AsyncThrowingStream<[NWEndpoint], any Error>,
        connect: @escaping @MainActor (NWEndpoint, PairedPeer) async throws -> any PeerChannel
    ) {
        self.peers = peers
        self.browse = browse
        self.connect = connect
    }

    /// A session channel to the Mac `deviceID`, and that Mac as paired. Throws when it is not
    /// paired (or the switch is off), or when no endpoint reached it.
    func dial(_ deviceID: String) async throws -> (channel: any PeerChannel, peer: PairedPeer) {
        guard let peer = peers().first(where: { $0.deviceID == deviceID }) else { throw PeerLinkError.notPaired }
        let last = lastWorked[deviceID]
        if let last, let channel = try await attempt(last, peer) { return (channel, peer) }
        for endpoint in await nearby() where endpoint != last {
            if let channel = try await attempt(endpoint, peer) { return (channel, peer) }
        }
        throw PeerLinkError.connectionFailed("\(peer.name) が見つかりません")
    }

    /// The channel when the Mac answered at `endpoint`; nil when that endpoint is another Mac or
    /// none. Only macOS refusing the local network ends the dial.
    private func attempt(_ endpoint: NWEndpoint, _ peer: PairedPeer) async throws -> (any PeerChannel)? {
        do {
            let channel = try await connect(endpoint, peer)
            lastWorked[peer.deviceID] = endpoint
            return channel
        } catch PeerLinkError.localNetworkDenied {
            throw PeerLinkError.localNetworkDenied
        } catch {
            try Task.checkCancellation()
            return nil
        }
    }

    /// The endpoints Bonjour sees: its first list that has any, within `browseTime`; none otherwise.
    private func nearby() async -> [NWEndpoint] {
        let endpoints = browse()
        return await withTaskGroup(of: [NWEndpoint]?.self) { group in
            group.addTask {
                do {
                    for try await found in endpoints where !found.isEmpty { return found }
                } catch {}
                return []
            }
            group.addTask {
                try? await Task.sleep(for: Self.browseTime)
                return nil
            }
            let first = await group.next() ?? nil
            group.cancelAll()
            return first ?? []
        }
    }
}
