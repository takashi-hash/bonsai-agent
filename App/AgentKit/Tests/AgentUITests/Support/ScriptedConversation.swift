import AgentCore
import Foundation
import ToolKit

/// Plays back fixed events instead of running the model, and keeps what it was sent (and, in
/// `seen`, the work's context it was sent in). With `hangs`, the answer never finishes (until the
/// person stops it). With `asks`, it first asks for an approval there, as a tool does.
struct ScriptedConversation: AgentConversation {
    var events: [AgentEvent] = []
    var failure: AgentError?
    var received: SentMessages?
    var seen: SeenContexts?
    var hangs = false
    var asks: (any Approver)?
    /// What it reports as its history.
    var entries: [HistoryEntry] = []

    func history() async -> [HistoryEntry] { entries }

    func saveCache(to file: URL, conversation id: String) async throws {}

    func send(_ text: String) -> AsyncThrowingStream<AgentEvent, Error> {
        AnswerStream.run { continuation in
            await received?.add(text)
            await seen?.add(ToolCallContext.conversation, callID: ToolCallContext.callID)
            _ = await asks?.requestApproval(ApprovalRequest(action: "書き換え", target: "memo.txt", reversibility: .reversible))
            for event in events { continuation.yield(event) }
            if hangs { try await Task.sleep(for: .seconds(3_600)) }
            if let failure { throw failure }
        }
    }
}
