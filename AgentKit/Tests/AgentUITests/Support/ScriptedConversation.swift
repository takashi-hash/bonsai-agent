import AgentCore
import Foundation

/// Plays back fixed events instead of running the model, and keeps what it was sent. With `hangs`,
/// the answer never finishes (until the person stops it).
struct ScriptedConversation: AgentConversation {
    var events: [AgentEvent] = []
    var failure: AgentError?
    var received: SentMessages?
    var hangs = false
    /// What it reports as its history.
    var entries: [HistoryEntry] = []

    func history() async -> [HistoryEntry] { entries }

    func saveCache(to file: URL, conversation id: String) async throws {}

    func send(_ text: String) -> AsyncThrowingStream<AgentEvent, Error> {
        AnswerStream.run { continuation in
            await received?.add(text)
            for event in events { continuation.yield(event) }
            if hangs { try await Task.sleep(for: .seconds(3_600)) }
            if let failure { throw failure }
        }
    }
}
