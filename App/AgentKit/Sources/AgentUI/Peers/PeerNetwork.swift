import Network
import PeerLink

/// The network under PeerService, PairingFlow and the requests this Mac sends (PeerDialer):
/// PeerLink's listener, browser and dialing in the app (`live`); stand-ins in the tests, which pass
/// channels in memory instead.
public struct PeerNetwork: Sendable {
    /// A listener that started: the connections it lets in, its port, and how to stop it.
    struct Listening: Sendable {
        let incoming: AsyncStream<PeerListener.Incoming>
        let port: UInt16
        let stop: @MainActor () -> Void
    }

    /// Starts listening as this Mac, letting pairings in while the window is open.
    var listen: @MainActor (DeviceIdentity, PeerStore, PairingWindow) async throws -> Listening
    /// The endpoints Bonjour finds (PeerBrowser).
    var browse: @MainActor () -> AsyncThrowingStream<[NWEndpoint], any Error>
    /// Opens a pairing connection to an endpoint.
    var dialToPair: @MainActor (NWEndpoint, DeviceIdentity, PeerStore) async throws -> any PeerChannel
    /// Opens a session connection to a paired Mac at an endpoint; only its pinned key is let in.
    var dialSession: @MainActor (NWEndpoint, PairedPeer, DeviceIdentity, PeerStore) async throws -> any PeerChannel
    /// This Mac's addresses with the listener's port, for typing on the other Mac.
    var addresses: @MainActor (UInt16) -> [String]

    /// On every interface, advertised over Bonjour.
    public static let live = PeerNetwork(
        listen: { identity, store, window in
            let listener = try PeerListener(identity: identity, store: store, window: window, place: .network)
            do {
                let port = try await listener.start()
                return Listening(incoming: listener.incoming, port: port.rawValue) { listener.stop() }
            } catch {
                listener.stop()
                throw error
            }
        },
        browse: { PeerBrowser.endpoints() },
        dialToPair: { endpoint, identity, store in
            try await NetworkPeerChannel.connect(to: endpoint, for: .pairing, as: identity, store: store)
        },
        dialSession: { endpoint, peer, identity, store in
            try await NetworkPeerChannel.connect(to: endpoint, for: .session(peer), as: identity, store: store)
        },
        addresses: { TypedAddress.thisMac(port: $0) })
}
