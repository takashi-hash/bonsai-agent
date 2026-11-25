import Foundation

/// Two channel ends joined in one process: for the tests of PeerLink and of the code built on it (a
/// scripted other Mac), where the network adds nothing but time. Frames arrive whole and in order;
/// closing either end ends both.
public final class InMemoryPeerChannel: PeerChannel {
    public let remoteKey: PeerKey
    private let incoming: AsyncStream<Data>
    private let outgoing: AsyncStream<Data>.Continuation
    private let returning: AsyncStream<Data>.Continuation

    /// The end held by the Mac with `first`'s key (it sees `second`), and the other end.
    public static func pair(_ first: PeerKey, _ second: PeerKey) -> (InMemoryPeerChannel, InMemoryPeerChannel) {
        let (toSecond, intoSecond) = AsyncStream.makeStream(of: Data.self)
        let (toFirst, intoFirst) = AsyncStream.makeStream(of: Data.self)
        return (
            InMemoryPeerChannel(remoteKey: second, incoming: toFirst, outgoing: intoSecond, returning: intoFirst),
            InMemoryPeerChannel(remoteKey: first, incoming: toSecond, outgoing: intoFirst, returning: intoSecond)
        )
    }

    private init(
        remoteKey: PeerKey, incoming: AsyncStream<Data>, outgoing: AsyncStream<Data>.Continuation,
        returning: AsyncStream<Data>.Continuation
    ) {
        self.remoteKey = remoteKey
        self.incoming = incoming
        self.outgoing = outgoing
        self.returning = returning
    }

    public func send(_ frame: Data) async throws {
        guard case .enqueued = outgoing.yield(frame) else { throw PeerLinkError.closed }
    }

    public func receive() async throws -> Data? {
        var iterator = incoming.makeAsyncIterator()
        return await iterator.next()
    }

    public func close() {
        outgoing.finish()
        returning.finish()
    }
}
