import Synchronization

/// Lets the model work on one thing at a time across the app: a turn of a conversation (the
/// chat's answer, a handover's summary), a conversation's prelude being built, or a whole
/// procedure run. ChatSession would run any number
/// of sessions at once, each with a cache of its own in memory, every one of them slower. Work
/// waits in the order it came. Work that starts inside work holding the queue is part of it and
/// runs at once: a child agent's turn inside its parent's tool call (ask_agent), a procedure's asks
/// and children inside the run. Waiting there would never end. The hold goes along as a task-local,
/// the way the answer's ToolCallBudget reaches a child. The app has one, `ModelHost.queue`.
/// Work that waits for something other than the model on the way (a tool call waiting for another
/// Mac's answer) gives the queue up meanwhile and takes it back before the work that has not
/// started (`yielding`): the work in line does not wait behind it, and two Macs asking each other
/// do not block each other.
public final class ModelQueue: Sendable {
    /// One piece of work that holds the queue or waits for it.
    final class Hold: Sendable {
        /// Where the work holds or waits, so `yielding` finds the queue from the task-local alone.
        let queue: ModelQueue

        init(queue: ModelQueue) {
            self.queue = queue
        }
    }

    /// The hold the running work belongs to; tasks made inside it take it along.
    @TaskLocal static var current: Hold?

    private struct State {
        var holder: Hold?
        /// In the order they get the queue: work coming back from `yielding`, in the order it came
        /// back, then work that has not started, in the order it came.
        var waiting: [Waiter] = []
        /// Work that gave the queue up in `yielding` and has not asked for it back yet.
        var away: [Hold] = []
    }

    private struct Waiter {
        let hold: Hold
        /// Comes back from `yielding`: it was running already, so it goes before the work that has
        /// not started.
        let returning: Bool
        let resume: CheckedContinuation<Void, any Error>
    }

    private let state = Mutex(State())

    public init() {}

    /// Runs `work` once the model is free, or at once inside work that holds the queue.
    /// - waiting: called when `work` has got in line behind other work (the screen can show 順番待ち).
    /// - Throws: CancellationError when the task is cancelled while it waits; what `work` throws.
    public func run<T>(
        isolation: isolated (any Actor)? = #isolation, waiting: () -> Void = {}, _ work: () async throws -> T
    ) async throws -> T {
        if let hold = Self.current, state.withLock({ $0.holder === hold }) { return try await work() }
        let hold = Hold(queue: self)
        try await take(hold, returning: false, waiting: waiting)
        defer { release(hold) }
        return try await Self.$current.withValue(hold) { try await work() }
    }

    /// Gives the queue up while `body` waits for something other than the model (a tool call
    /// waiting for another Mac's answer), so the next work in line runs meanwhile, and takes it back
    /// once `body` returns or throws: before the work that has not started, since this work was
    /// running already. The caller then holds the queue again, and work it starts runs at once.
    /// Meanwhile `run` inside `body`, or in a task the work made, waits in line like any other work;
    /// one still waiting when the work comes back waits for the work, so the work must not wait for
    /// it then. Outside work that holds the queue, and inside `body` again, it just runs `body`.
    /// - waiting: called when coming back has got in line behind other work (the screen can show 順番待ち).
    /// - Throws: what `body` throws; instead CancellationError when the task is cancelled while it
    ///   waits to come back, or when the work ended meanwhile (in a task it left running). Then the
    ///   caller no longer holds the queue.
    public static func yielding<T>(
        isolation: isolated (any Actor)? = #isolation, waiting: () -> Void = {}, _ body: () async throws -> T
    ) async throws -> T {
        guard let hold = current, hold.queue.giveUp(hold) else { return try await body() }
        let result: Result<T, any Error>
        do {
            result = .success(try await body())
        } catch {
            result = .failure(error)
        }
        try await hold.queue.take(hold, returning: true, waiting: waiting)
        return try result.get()
    }

    /// Returns once `hold` has the queue: at once when it is free, otherwise after the work before
    /// it, once `waiting` was told. Coming back from `yielding` (`returning`), it goes before the
    /// work that has not started, and only while its work goes on. Throws when the task is cancelled
    /// while it waits; its place goes to the ones behind it.
    private func take(
        _ hold: Hold, returning: Bool, isolation: isolated (any Actor)? = #isolation, waiting: () -> Void
    ) async throws {
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
                let now: Result<Void, any Error>? = state.withLock { state in
                    if returning {
                        // Not away any more: its work ended meanwhile (`release`), and nothing would release it.
                        guard let away = state.away.firstIndex(where: { $0 === hold }) else {
                            return .failure(CancellationError())
                        }
                        state.away.remove(at: away)
                    }
                    if state.holder == nil {
                        state.holder = hold
                        return .success(())
                    }
                    if Task.isCancelled { return .failure(CancellationError()) }
                    let place = returning ? state.waiting.firstIndex(where: { !$0.returning }) : nil
                    state.waiting.insert(
                        Waiter(hold: hold, returning: returning, resume: continuation), at: place ?? state.waiting.endIndex)
                    return nil
                }
                if let now { continuation.resume(with: now) } else { waiting() }
            }
        } onCancel: {
            let waiter = state.withLock { state in
                state.waiting.firstIndex { $0.hold === hold }.map { state.waiting.remove(at: $0).resume }
            }
            waiter?.resume(throwing: CancellationError())
        }
    }

    /// Hands the queue `hold` has to the next one waiting, to ask for it back later (`yielding`).
    /// - Returns: false when `hold` does not have the queue: then there is nothing to give up.
    private func giveUp(_ hold: Hold) -> Bool {
        let (gaveUp, next) = state.withLock { state -> (Bool, CheckedContinuation<Void, any Error>?) in
            guard state.holder === hold else { return (false, nil) }
            state.away.append(hold)
            return (true, Self.handOver(&state))
        }
        next?.resume()
        return gaveUp
    }

    /// Ends `hold`'s work: hands the queue on only when `hold` has it (stopped while it came back,
    /// the queue is someone else's), and keeps `hold` from coming back later. A task the work left
    /// running may still be in `yielding` (ChatSession runs tool calls in a task of its own, stopped
    /// after the answer), and would otherwise hold the queue with nobody to release it.
    private func release(_ hold: Hold) {
        let (next, stopped) = state.withLock {
            state -> (CheckedContinuation<Void, any Error>?, CheckedContinuation<Void, any Error>?) in
            state.away.removeAll { $0 === hold }
            let stopped = state.waiting.firstIndex { $0.hold === hold }.map { state.waiting.remove(at: $0).resume }
            return (state.holder === hold ? Self.handOver(&state) : nil, stopped)
        }
        stopped?.resume(throwing: CancellationError())
        next?.resume()
    }

    /// Gives the queue to the first one waiting, or leaves it free; for the one that holds it.
    private static func handOver(_ state: inout State) -> CheckedContinuation<Void, any Error>? {
        guard !state.waiting.isEmpty else {
            state.holder = nil
            return nil
        }
        let next = state.waiting.removeFirst()
        state.holder = next.hold
        return next.resume
    }
}
