import AgentCore
import Foundation

/// Stands in for the model: answers every message with the same text.
struct AnsweringConversation: AgentConversation {
    let answer: String

    func history() async -> [HistoryEntry] { [] }

    func saveCache(to file: URL, conversation id: String) async throws {}

    func send(_ text: String) -> AsyncThrowingStream<AgentEvent, Error> {
        AnswerStream.run { continuation in
            continuation.yield(.text(answer))
            continuation.yield(.finished(TurnStats(seconds: 0, passes: [])))
        }
    }
}
