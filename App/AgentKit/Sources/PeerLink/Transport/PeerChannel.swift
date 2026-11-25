import Foundation

/// An ordered connection to another Mac that carries whole frames, one message each, and knows the
/// key the other end proved when it was opened. NetworkPeerChannel (TLS 1.3 over TCP) is the one
/// the app uses; InMemoryPeerChannel joins two ends in one process.
public protocol PeerChannel: Sendable {
    /// The long-term key the other end showed (and proved it holds) when the channel opened.
    var remoteKey: PeerKey { get }

    func send(_ frame: Data) async throws

    /// The next frame, or nil once the other end closed.
    func receive() async throws -> Data?

    /// Ends the channel; a waiting `receive` on either end returns nil.
    func close()
}
