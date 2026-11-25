import Testing

@testable import AgentCore

/// The model works on one thing at a time: other work waits its turn, in order, and work inside
/// work that has the model runs at once.
struct ModelQueueTests {
    /// Each piece is told when it has to wait (the screen's 順番待ち), and they go in the order they came.
    @Test func workWaitsItsTurnInTheOrderItCame() async throws {
        let queue = ModelQueue()
        let log = WorkLog()
        let (release, releasing) = AsyncStream<Void>.makeStream()
        let first = Task {
            try await queue.run(waiting: { log.add("first waits") }) {
                log.add("first")
                for await _ in release { break }
            }
        }
        await log.waitFor("first")
        let second = Task { try await queue.run(waiting: { log.add("second waits") }) { log.add("second") } }
        await log.waitFor("second waits")
        let third = Task { try await queue.run(waiting: { log.add("third waits") }) { log.add("third") } }
        await log.waitFor("third waits")

        releasing.yield()
        try await first.value
        try await second.value
        try await third.value

        #expect(log.all == ["first", "second waits", "third waits", "second", "third"])
    }

    /// A child agent's turn runs inside a tool call of its parent's turn, in a stream of its own
    /// (AnswerStream, as ask_agent and a procedure's 子に頼む start it; ChatSession runs the tool
    /// call in a task of its own the same way), and takes the queue the parent's turn holds. It
    /// runs at once: waiting for its parent would never end.
    @Test(.timeLimit(.minutes(1))) func workInsideWorkThatHasTheModelRunsAtOnce() async throws {
        let queue = ModelQueue()
        let log = WorkLog()
        try await queue.run {
            let child = AnswerStream.run { (continuation: AsyncThrowingStream<String, Error>.Continuation) in
                try await queue.run(waiting: { log.add("child waits") }) {
                    let grandchild = AnswerStream.run { (inner: AsyncThrowingStream<String, Error>.Continuation) in
                        try await queue.run(waiting: { log.add("grandchild waits") }) { _ = inner.yield("grandchild") }
                    }
                    for try await line in grandchild { continuation.yield(line) }
                    continuation.yield("child")
                }
            }
            for try await line in child { log.add(line) }
        }
        #expect(log.all == ["grandchild", "child"])
    }

    /// Stopped while it waits (the person pressed 停止), work leaves the queue to the ones after it.
    @Test func workStoppedWhileWaitingGivesUpItsPlace() async throws {
        let queue = ModelQueue()
        let log = WorkLog()
        let (release, releasing) = AsyncStream<Void>.makeStream()
        let first = Task {
            try await queue.run {
                log.add("first")
                for await _ in release { break }
            }
        }
        await log.waitFor("first")
        let stopped = Task { try await queue.run(waiting: { log.add("stopped waits") }) { log.add("stopped") } }
        await log.waitFor("stopped waits")
        let next = Task { try await queue.run(waiting: { log.add("next waits") }) { log.add("next") } }
        await log.waitFor("next waits")

        stopped.cancel()
        await #expect(throws: CancellationError.self) { try await stopped.value }
        releasing.yield()
        try await first.value
        try await next.value

        #expect(log.all == ["first", "stopped waits", "next waits", "next"])
    }
}
