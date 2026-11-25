import AgentCore
import FileTools
import Foundation
import ToolKit

/// Stands in for the model: says `before`, calls one of the real file tools, then answers.
/// Lets the whole run → record → grade path be tested in milliseconds.
struct ScriptedAgent: AgentConversation {
    let workspace: FileWorkspace
    let toolName: String?
    let arguments: [String: ToolArguments.Value]
    let answer: String
    /// What it writes before the tool call (on the way, not what goes back to another Mac).
    var before = ""
    /// What it reports as its history.
    var entries: [HistoryEntry] = []

    func history() async -> [HistoryEntry] { entries }

    func saveCache(to file: URL, conversation id: String) async throws {}

    func send(_ text: String) -> AsyncThrowingStream<AgentEvent, Error> {
        AnswerStream.run { continuation in
            let tools: [any AgentTool] = [
                ListFolderTool(workspace: workspace), CreateFileTool(workspace: workspace), MoveToTrashTool(workspace: workspace),
            ]
            if !before.isEmpty { continuation.yield(.text(before)) }
            if let toolName, let tool = tools.first(where: { $0.name == toolName }) {
                let call = ToolInvocation(tool, arguments: arguments)
                continuation.yield(.toolStarted(call))
                let result: String
                do { result = try await tool.call(ToolArguments(arguments)) } catch { result = "エラー: \(error)" }
                continuation.yield(.toolFinished(call, result: result, seconds: 0.01))
            }
            continuation.yield(.text(answer))
            continuation.yield(
                .finished(TurnStats(seconds: 0.1, passes: [PassStats(cachedPromptTokens: 0, newPromptTokens: 20, generatedTokens: 5)])))
        }
    }
}
