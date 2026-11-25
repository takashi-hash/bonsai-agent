import Network
import PeerLink

@testable import AgentUI

/// Stands in for the network under PeerService and PairingFlow: a listener that lets in what the
/// test hands it, the Macs nearby that the test makes up, and dialing that answers each address the
/// way the test said (a channel in memory, or an error).
@MainActor
final class FakePeerNetwork {
    static let port: UInt16 = 52341

    private(set) var listens = 0
    private(set) var stops = 0
    /// Starting the listener fails with this, when set.
    var listenFailure: PeerLinkError?
    var nearby: [NWEndpoint] = []
    var answers: [NWEndpoint: Result<any PeerChannel, PeerLinkError>] = [:]
    private var incoming: AsyncStream<PeerListener.Incoming>.Continuation?

    var network: PeerNetwork {
        PeerNetwork(
            listen: { _, _, _ in
                self.listens += 1
                if let failure = self.listenFailure { throw failure }
                let (stream, continuation) = AsyncStream.makeStream(of: PeerListener.Incoming.self)
                self.incoming = continuation
                return PeerNetwork.Listening(incoming: stream, port: Self.port) {
                    self.stops += 1
                    continuation.finish()
                }
            },
            browse: {
                let nearby = self.nearby
                return AsyncThrowingStream { $0.yield(nearby) }
            },
            dialToPair: { endpoint, _, _ in try self.answers[endpoint, default: .failure(.closed)].get() },
            dialSession: { endpoint, _, _, _ in try self.answers[endpoint, default: .failure(.closed)].get() },
            addresses: { ["192.0.2.10:\($0)"] })
    }

    /// What the listener lets in next.
    func letIn(_ connection: PeerListener.Incoming) {
        incoming?.yield(connection)
    }
}
