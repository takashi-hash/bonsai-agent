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

    /// A turn whose tool call waits for something other than the model (another Mac's answer) gives
    /// the queue up meanwhile, so the work in line runs. It comes back before the work that came
    /// later, told it waits (順番待ち), and a child it asks then runs at once again.
    @Test func workWaitingForSomethingElseLetsOthersRunAndComesBackFirst() async throws {
        let queue = ModelQueue()
        let log = WorkLog()
        let (call, calling) = AsyncStream<Void>.makeStream()
        let (answer, answering) = AsyncStream<Void>.makeStream()
        let (release, releasing) = AsyncStream<Void>.makeStream()
        let turn = Task {
            try await queue.run {
                log.add("turn")
                for await _ in call { break }
                try await ModelQueue.yielding(waiting: { log.add("turn waits to come back") }) {
                    for await _ in answer { break }
                }
                try await queue.run(waiting: { log.add("child waits") }) { log.add("child") }
            }
        }
        await log.waitFor("turn")
        let other = Task {
            try await queue.run(waiting: { log.add("other waits") }) {
                log.add("other")
                for await _ in release { break }
            }
        }
        await log.waitFor("other waits")
        calling.yield()
        await log.waitFor("other")
        let later = Task { try await queue.run(waiting: { log.add("later waits") }) { log.add("later") } }
        await log.waitFor("later waits")
        answering.yield()
        await log.waitFor("turn waits to come back")

        releasing.yield()
        try await turn.value
        try await other.value
        try await later.value

        #expect(log.all == ["turn", "other waits", "other", "later waits", "turn waits to come back", "child", "later"])
    }

    /// Two chats each waiting for another Mac while a request runs: they come back in the order
    /// their answers came.
    @Test func workComingBackGoesInTheOrderItCameBack() async throws {
        let queue = ModelQueue()
        let log = WorkLog()
        let (firstAnswer, answeringFirst) = AsyncStream<Void>.makeStream()
        let (secondAnswer, answeringSecond) = AsyncStream<Void>.makeStream()
        let (release, releasing) = AsyncStream<Void>.makeStream()
        func turn(_ name: String, answer: AsyncStream<Void>) -> Task<Void, any Error> {
            Task {
                try await queue.run {
                    try await ModelQueue.yielding(waiting: { log.add("\(name) waits") }) {
                        log.add(name)
                        for await _ in answer { break }
                    }
                    log.add("\(name) back")
                }
            }
        }
        let first = turn("first", answer: firstAnswer)
        await log.waitFor("first")
        let second = turn("second", answer: secondAnswer)
        await log.waitFor("second")
        let request = Task {
            try await queue.run {
                log.add("request")
                for await _ in release { break }
            }
        }
        await log.waitFor("request")
        answeringFirst.yield()
        await log.waitFor("first waits")
        answeringSecond.yield()
        await log.waitFor("second waits")

        releasing.yield()
        try await request.value
        try await first.value
        try await second.value

        #expect(log.all == ["first", "second", "request", "first waits", "second waits", "first back", "second back"])
    }

    /// Stopped while it waits to come back, the turn ends without the queue, and its end leaves the
    /// queue with the work that has it.
    @Test func workStoppedWhileComingBackLeavesTheQueueToTheOneThatHasIt() async throws {
        let queue = ModelQueue()
        let log = WorkLog()
        let (answer, answering) = AsyncStream<Void>.makeStream()
        let (release, releasing) = AsyncStream<Void>.makeStream()
        let turn = Task {
            try await queue.run {
                try await ModelQueue.yielding(waiting: { log.add("turn waits to come back") }) {
                    log.add("turn")
                    for await _ in answer { break }
                }
                log.add("turn back")
            }
        }
        await log.waitFor("turn")
        let other = Task {
            try await queue.run {
                log.add("other")
                for await _ in release { break }
            }
        }
        await log.waitFor("other")
        answering.yield()
        await log.waitFor("turn waits to come back")

        turn.cancel()
        await #expect(throws: CancellationError.self) { try await turn.value }
        let next = Task { try await queue.run(waiting: { log.add("next waits") }) { log.add("next") } }
        await log.waitFor("next waits")
        releasing.yield()
        try await other.value
        try await next.value

        #expect(log.all == ["turn", "other", "turn waits to come back", "next waits", "next"])
    }

    /// ChatSession runs a tool call in a task of its own, which is stopped after the answer ends.
    /// Such a task, waiting for another Mac when the answer ended, does not take the queue back:
    /// nothing would release it.
    @Test(.timeLimit(.minutes(1))) func workThatEndedIsNotTakenBackByATaskItLeftRunning() async throws {
        let queue = ModelQueue()
        let log = WorkLog()
        let (answer, answering) = AsyncStream<Void>.makeStream()
        let leftRunning = try await queue.run {
            let call = Task {
                try await ModelQueue.yielding {
                    log.add("call")
                    for await _ in answer { break }
                }
            }
            await log.waitFor("call")
            return call
        }

        answering.yield()
        await #expect(throws: CancellationError.self) { try await leftRunning.value }
        try await queue.run(waiting: { log.add("next waits") }) { log.add("next") }

        #expect(log.all == ["call", "next"])
    }

    /// Outside work that holds the queue, and inside `yielding` again (the hold is given up), it
    /// just runs: it never gives up the queue other work has. Meanwhile the tasks the turn starts
    /// take the queue like any other work, in line.
    @Test(.timeLimit(.minutes(1))) func yieldingWithoutTheQueueJustRuns() async throws {
        let queue = ModelQueue()
        let log = WorkLog()
        let (release, releasing) = AsyncStream<Void>.makeStream()
        try await ModelQueue.yielding(waiting: { log.add("outside waits") }) { log.add("outside") }
        try await queue.run {
            try await ModelQueue.yielding {
                let first = Task {
                    try await queue.run {
                        log.add("first")
                        for await _ in release { break }
                    }
                }
                await log.waitFor("first")
                try await ModelQueue.yielding(waiting: { log.add("inner waits") }) { log.add("inner") }
                let second = Task { try await queue.run(waiting: { log.add("second waits") }) { log.add("second") } }
                await log.waitFor("second waits")
                releasing.yield()
                try await first.value
                try await second.value
            }
            log.add("turn back")
        }

        #expect(log.all == ["outside", "first", "inner", "second waits", "second", "turn back"])
    }
}
