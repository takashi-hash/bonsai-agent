import Foundation
import Network
import Synchronization

/// A PeerChannel over TLS 1.3 and TCP (Network.framework): the local network, an Ethernet or
/// Thunderbolt cable, Wi-Fi, or peer-to-peer Wi-Fi (AWDL). Each frame carries its length in front
/// (FrameDecoder).
public final class NetworkPeerChannel: PeerChannel {
    /// What a dialed connection is for.
    public enum Purpose: Sendable {
        /// A session with a paired Mac: only its pinned key is accepted.
        case session(PairedPeer)
        /// Pairing: any key; Pairing.initiate then has both people compare it.
        case pairing
    }

    public let remoteKey: PeerKey
    /// The application protocol agreed in the handshake, which says what the connection is for.
    let applicationProtocol: PeerTLS.ApplicationProtocol?
    private let connection: NWConnection
    private let decoder = Mutex(FrameDecoder())

    /// Dials `endpoint` (a PeerBrowser result, or a typed host and port) and finishes the handshake.
    /// A Mac that turns this one away in TLS 1.3 does so after the handshake, so that shows as
    /// `refusedByPeer` on the first receive.
    public static func connect(
        to endpoint: NWEndpoint, for purpose: Purpose, as identity: DeviceIdentity, store: PeerStore
    ) async throws -> NetworkPeerChannel {
        let admission = PeerAdmission(identity: identity, store: store)
        let (expected, applicationProtocol): (PeerAdmission.Purpose, PeerTLS.ApplicationProtocol) =
            switch purpose {
            case .session(let peer): (.dialingSession(peer), .session)
            case .pairing: (.dialingPairing, .pairing)
            }
        let refusal = Refusal()
        let parameters = try PeerTLS.parameters(identity: identity, protocols: [applicationProtocol]) { presented in
            refusal.note(admission.refusal(for: expected, deviceID: presented.deviceID, key: presented.key))
        }
        do {
            return try await open(NWConnection(to: endpoint, using: parameters))
        } catch {
            throw refusal.reason ?? error
        }
    }

    /// Starts `connection` (with PeerTLS parameters) and waits until its handshake finished, failed or
    /// ran over PeerLimits.handshake. `ended` runs once, when the connection is over.
    static func open(_ connection: NWConnection, ended: @escaping @Sendable () -> Void = {}) async throws -> NetworkPeerChannel {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
            let handshake = OneShot(continuation)
            connection.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    handshake.resume(with: .success(()))
                case .waiting(let error), .failed(let error):
                    // Local network privacy shows on the path; the error itself is only "no route".
                    let denied = connection.currentPath?.unsatisfiedReason == .localNetworkDenied
                    handshake.resume(with: .failure(denied ? .localNetworkDenied : PeerLinkError(error)))
                    connection.cancel()
                case .cancelled:
                    handshake.resume(with: .failure(.closed))
                    ended()
                default:
                    break
                }
            }
            let queue = DispatchQueue(label: "PeerLink connection")
            queue.asyncAfter(deadline: .now() + PeerLimits.handshake) {
                guard handshake.isWaiting else { return }
                handshake.resume(with: .failure(.handshakeTimedOut))
                connection.cancel()
            }
            connection.start(queue: queue)
        }
        guard let key = PeerTLS.remoteKey(of: connection) else {
            connection.cancel()
            throw PeerLinkError.connectionFailed("相手の証明書がありません")
        }
        return NetworkPeerChannel(connection: connection, remoteKey: key)
    }

    private init(connection: NWConnection, remoteKey: PeerKey) {
        self.connection = connection
        self.remoteKey = remoteKey
        applicationProtocol = PeerTLS.applicationProtocol(of: connection)
    }

    public func send(_ frame: Data) async throws {
        let bytes = try FrameDecoder.encode(frame)
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
            connection.send(
                content: bytes,
                completion: .contentProcessed { error in
                    continuation.resume(with: error.map { .failure(PeerLinkError($0)) } ?? .success(()))
                })
        }
    }

    public func receive() async throws -> Data? {
        while true {
            if let frame = try decoder.withLock({ try $0.next() }) { return frame }
            guard let bytes = try await read() else { return nil }
            decoder.withLock { $0.append(bytes) }
        }
    }

    public func close() {
        connection.cancel()
    }

    /// The next bytes from the network; nil once the other end (or `close`) ended the connection.
    private func read() async throws -> Data? {
        try await withCheckedThrowingContinuation { continuation in
            connection.receive(minimumIncompleteLength: 1, maximumLength: 64 * 1024) { data, _, _, error in
                if let data, !data.isEmpty {
                    continuation.resume(returning: data)
                } else if let error, error != .posix(.ECANCELED) {
                    continuation.resume(throwing: PeerLinkError(error))
                } else {
                    // The other end finished, or `close` cancelled the connection.
                    continuation.resume(returning: nil)
                }
            }
        }
    }

    /// Why this side's verify block turned the other side away, kept for the error `connect` throws.
    private final class Refusal: Sendable {
        private let value = Mutex<PeerLinkError?>(nil)

        var reason: PeerLinkError? { value.withLock { $0 } }

        /// Keeps `reason` (nil when let in) and returns it, for the verify block.
        func note(_ reason: PeerLinkError?) -> PeerLinkError? {
            value.withLock { $0 = reason }
            return reason
        }
    }
}
