import AgentCore
import Observation

/// Carries the shown conversation over into a new one once it has grown past the limit
/// (Compaction): the model writes the summary, and the record to start again from comes back with
/// that as its history, a note at the end of its transcript and no context size yet. The person
/// can stop it while the summary is being written.
@MainActor
@Observable
final class ConversationHandover {
    let compaction: Compaction
    private(set) var isRunning = false
    /// The handover being made, so tests can wait for it.
    private(set) var task: Task<Void, Never>?

    init(_ compaction: Compaction) {
        self.compaction = compaction
    }

    func isDue(_ contextTokens: Int?) -> Bool {
        (contextTokens ?? 0) >= compaction.limit
    }

    /// - finish: given the record to start again from, or the error (CancellationError when stopped).
    func start(
        _ conversation: any AgentConversation, record: ConversationRecord,
        finish: @escaping @MainActor (Result<ConversationRecord, any Error>) async -> Void
    ) {
        isRunning = true
        task = Task {
            let result: Result<ConversationRecord, any Error>
            do {
                let history = try await compaction.compactor.handover(from: conversation, history: record.history)
                try Task.checkCancellation()
                var record = record
                record.transcript.addNotice("会話を整理しました。ここまでを要約して、続きはそこから始めます")
                record.history = history
                record.contextTokens = nil
                result = .success(record)
            } catch {
                result = .failure(error)
            }
            isRunning = false
            task = nil
            await finish(result)
        }
    }

    func stop() {
        task?.cancel()
    }
}
