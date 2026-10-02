import AgentCore
import Foundation
import ToolKit

/// Stands in for a child agent's conversation: plays back fixed events. With `refuses`, the person
/// refuses something during its work (as a card answered with 断る would note it); with `stops`,
/// the answer ends with that error after the events.
struct ScriptedChild: AgentConversation {
    let events: [AgentEvent]
    var refuses = false
    var stops: AgentError?

    func history() async -> [HistoryEntry] { [] }

    func saveCache(to file: URL, conversation id: String) async throws {}

    func send(_ text: String) -> AsyncThrowingStream<AgentEvent, Error> {
        AnswerStream.run { continuation in
            if refuses { ToolCallContext.turn?.noteRefusal() }
            for event in events { continuation.yield(event) }
            if let stops { throw stops }
        }
    }
}
