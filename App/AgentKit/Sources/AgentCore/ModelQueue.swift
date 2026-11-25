import Synchronization

/// Lets the model work on one thing at a time across the app: a turn of a conversation (the
/// chat's answer, a handover's summary), a conversation's prelude being built, or a whole
/// procedure run. ChatSession would run any number
/// of sessions at once, each with a cache of its own in memory, every one of them slower. Work
/// waits in the order it came. Work that starts inside work holding the queue is part of it and
/// runs at once: a child agent's turn inside its parent's tool call (ask_agent), a procedure's asks
/// and children inside the run. Waiting there would never end. The hold goes along as a task-local,
/// the way the answer's ToolCallBudget reaches a child. The app has one, `ModelHost.queue`.
public final class ModelQueue: Sendable {
    /// One piece of work that holds the queue or waits for it.
    final class Hold: Sendable {}

    /// The hold the running work belongs to; tasks made inside it take it along.
    @TaskLocal static var current: Hold?

    private struct State {
        var holder: Hold?
        /// In the order they came; the first one gets the queue next.
        var waiting: [(hold: Hold, resume: CheckedContinuation<Void, any Error>)] = []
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
        let hold = Hold()
        try await take(hold, waiting: waiting)
        defer { release() }
        return try await Self.$current.withValue(hold) { try await work() }
    }

    /// Returns once `hold` has the queue: at once when it is free, otherwise after the work before
    /// it, once `waiting` was told. Throws when the task is cancelled while it waits; its place goes
    /// to the ones behind it.
    private func take(_ hold: Hold, isolation: isolated (any Actor)? = #isolation, waiting: () -> Void) async throws {
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
                let now: Result<Void, any Error>? = state.withLock { state in
                    if state.holder == nil {
                        state.holder = hold
                        return .success(())
                    }
                    if Task.isCancelled { return .failure(CancellationError()) }
                    state.waiting.append((hold, continuation))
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

    /// Hands the queue to the first one waiting, or leaves it free.
    private func release() {
        let next = state.withLock { state -> CheckedContinuation<Void, any Error>? in
            guard !state.waiting.isEmpty else {
                state.holder = nil
                return nil
            }
            let next = state.waiting.removeFirst()
            state.holder = next.hold
            return next.resume
        }
        next?.resume()
    }
}
