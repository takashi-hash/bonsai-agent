import Foundation

@testable import MCPTools

/// A transport with nobody on the other side: takes every line and answers none, until closed.
final class SilentTransport: MCPTransport, Sendable {
    private let lines: AsyncStream<Data>
    private let continuation: AsyncStream<Data>.Continuation

    init() {
        (lines, continuation) = AsyncStream.makeStream(of: Data.self)
    }

    func send(_ line: Data) async throws {}

    func receive() async throws -> Data? {
        var iterator = lines.makeAsyncIterator()
        return await iterator.next()
    }

    func close() {
        continuation.finish()
    }
}
