import Testing

@testable import ToolKit

/// Waiting a limited time for the first wanted element of a sequence.
struct AsyncSequenceFirstWithinTests {
    @Test func theFirstWantedElementOrNoneWithinTheLimit() async {
        let numbers = AsyncStream { continuation in
            for number in [0, 2, 3] { continuation.yield(number) }
            continuation.finish()
        }
        #expect(await numbers.first(within: .seconds(60)) { $0 > 0 } == 2)

        let failing = AsyncThrowingStream<Int, any Error> { $0.finish(throwing: CancellationError()) }
        #expect(await failing.first(within: .seconds(60)) == nil)

        let (silent, open) = AsyncStream.makeStream(of: Int.self)
        #expect(await silent.first(within: .milliseconds(10)) == nil)
        open.finish()
    }
}
