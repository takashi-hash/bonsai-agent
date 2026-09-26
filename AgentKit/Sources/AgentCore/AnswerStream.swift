/// The event stream of one answer. `work` runs in a task and yields the events; the stream ends when
/// it returns and fails with what it throws. Stopping the stream (the person pressed 停止, or the
/// answer this one runs in was stopped) cancels the task, and with it the model and a running tool.
/// The conversations make their streams here, so they all stop and end the same way.
public enum AnswerStream {
    public typealias Continuation = AsyncThrowingStream<AgentEvent, Error>.Continuation

    public static func run(
        _ work: @escaping @Sendable (Continuation) async throws -> Void
    ) -> AsyncThrowingStream<AgentEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    try await work(continuation)
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}
