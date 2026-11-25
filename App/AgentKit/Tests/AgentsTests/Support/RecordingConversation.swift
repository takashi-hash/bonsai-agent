import AgentCore
import Foundation
import ToolKit

/// Stands in for the model: keeps every message it is sent and the record of the answer to it
/// (ToolCallContext.turn: whether it counted as having read untrusted text, what it remembers), and
/// answers nothing.
actor RecordingConversation: AgentConversation {
    private(set) var messages: [String] = []
    private(set) var turns: [TurnRecord?] = []

    var sawUntrustedText: [Bool] { turns.map { $0?.sawText(from: .webPage) ?? false } }

    nonisolated func send(_ text: String) -> AsyncThrowingStream<AgentEvent, Error> {
        AnswerStream.run { _ in
            await self.record(text, turn: ToolCallContext.turn)
        }
    }

    func history() async -> [HistoryEntry] { messages.map(HistoryEntry.user) }

    func saveCache(to file: URL, conversation id: String) async throws {}

    private func record(_ text: String, turn: TurnRecord?) {
        messages.append(text)
        turns.append(turn)
    }
}
