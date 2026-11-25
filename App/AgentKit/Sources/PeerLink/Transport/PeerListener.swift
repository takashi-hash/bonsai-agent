import Foundation
import Network
import Synchronization

/// Accepts other Macs' connections, each judged in its TLS handshake by PeerAdmission: sessions
/// from paired Macs, and pairing while the window is open. On the network it is advertised over
/// Bonjour under a name every Mac shares (so the name tells nobody which Mac it is), accepts only
/// local-network peers, and is reachable over peer-to-peer Wi-Fi too. At most
/// PeerLimits.connections are open at once.
public final class PeerListener: Sendable {
    /// Where it listens.
    enum Place: Sendable {
        /// Every interface, advertised over Bonjour.
        case network
        /// 127.0.0.1 only, not advertised: for tests.
        case loopback
    }

    /// A connection whose handshake finished. Its channel is a NetworkPeerChannel, given as any
    /// PeerChannel so that the code that takes it can be tested over InMemoryPeerChannel.
    public enum Incoming: Sendable {
        /// A paired Mac opening a session.
        case session(any PeerChannel, PairedPeer)
        /// A Mac that wants to pair (only while the window is open): give it to Pairing.respond.
        case pairing(any PeerChannel)
        /// A paired device was turned away because it showed a different key: warn the person.
        case keyChanged(PairedPeer)
    }

    static let serviceType = "_bonsaiagent._tcp"

    public let incoming: AsyncStream<Incoming>
    private let continuation: AsyncStream<Incoming>.Continuation
    private let listener: NWListener
    private let store: PeerStore
    private let openConnections = Mutex(0)

    /// On every interface, advertised over Bonjour.
    public convenience init(identity: DeviceIdentity, store: PeerStore, window: PairingWindow) throws {
        try self.init(identity: identity, store: store, window: window, place: .network)
    }

    init(identity: DeviceIdentity, store: PeerStore, window: PairingWindow, place: Place) throws {
        let (incoming, continuation) = AsyncStream.makeStream(of: Incoming.self)
        let admission = PeerAdmission(identity: identity, store: store)
        let parameters = try PeerTLS.parameters(identity: identity, protocols: PeerTLS.ApplicationProtocol.allCases) { presented in
            let purpose: PeerAdmission.Purpose = presented.applicationProtocol == .pairing ? .acceptingPairing(window) : .acceptingSession
            let refusal = admission.refusal(for: purpose, deviceID: presented.deviceID, key: presented.key)
            if case .keyChanged(let peer) = refusal { continuation.yield(.keyChanged(peer)) }
            return refusal
        }
        parameters.acceptLocalOnly = true
        if case .loopback = place {
            parameters.requiredLocalEndpoint = .hostPort(host: .ipv4(.loopback), port: .any)
        }
        do {
            listener = try NWListener(using: parameters)
        } catch {
            throw PeerLinkError.connectionFailed(error.localizedDescription)
        }
        if case .network = place {
            listener.service = NWListener.Service(name: "Bonsai Agent", type: Self.serviceType)
        }
        self.incoming = incoming
        self.continuation = continuation
        self.store = store
    }

    /// Starts listening and returns the port (to type on the other Mac when Bonjour cannot reach it).
    public func start() async throws -> NWEndpoint.Port {
        listener.newConnectionHandler = { [weak self] connection in
            guard let self else { return connection.cancel() }
            accept(connection)
        }
        return try await withCheckedThrowingContinuation { continuation in
            let started = OneShot(continuation)
            listener.stateUpdateHandler = { [listener] state in
                switch state {
                case .ready:
                    if let port = listener.port { started.resume(with: .success(port)) }
                case .failed(let error), .waiting(let error):
                    started.resume(with: .failure(PeerLinkError(error)))
                default:
                    break
                }
            }
            listener.start(queue: DispatchQueue(label: "PeerLink listener"))
        }
    }

    /// Stops accepting; channels already handed out stay open.
    public func stop() {
        listener.cancel()
        continuation.finish()
    }

    private func accept(_ connection: NWConnection) {
        let admitted = openConnections.withLock { count in
            guard count < PeerLimits.connections else { return false }
            count += 1
            return true
        }
        guard admitted else { return connection.cancel() }
        Task {
            guard let channel = try? await NetworkPeerChannel.open(connection, ended: { self.openConnections.withLock { $0 -= 1 } })
            else { return }
            route(channel)
        }
    }

    /// Hands the channel out by what it is for (the handshake already judged the other side).
    private func route(_ channel: NetworkPeerChannel) {
        switch channel.applicationProtocol {
        case .pairing?:
            continuation.yield(.pairing(channel))
        case .session?:
            guard let peer = store.peer(with: channel.remoteKey) else { return channel.close() }
            continuation.yield(.session(channel, peer))
        case nil:
            channel.close()
        }
    }
}
