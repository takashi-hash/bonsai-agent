import Foundation
import MLXLMCommon
import ToolKit

/// Runs the tools the model calls during a turn and reports each call as events.
/// This is the handler ChatSession calls between generation passes. A result goes back with the
/// chat template's marks broken (TemplateTokens): it may carry a page's or a file's text.
struct ToolDispatcher: Sendable {
    let tools: [String: any AgentTool]

    init(tools: [any AgentTool]) {
        self.tools = Dictionary(uniqueKeysWithValues: tools.map { ($0.name, $0) })
    }

    /// Made once per answer, so each answer has its own ToolCallBudget and TurnRecord. A child
    /// agent's answer is made inside a tool call of another answer: its budget is a share of that
    /// answer's, and its tools use that answer's record (see ToolRunner).
    func handler(reporting continuation: AnswerStream.Continuation) -> @Sendable (ToolCall) async throws -> String {
        let tools = self.tools
        let budget = ToolCallBudget(inside: ToolCallBudget.current)
        let turn = TurnRecord()
        return { call in
            let name = call.function.name
            let arguments = ToolCallArguments.decode(call.function.arguments)
            let invocation =
                tools[name].map { ToolInvocation($0, arguments: arguments.values) }
                ?? ToolInvocation(name: name, displayName: name, symbol: "questionmark", arguments: arguments.values)
            continuation.yield(.toolStarted(invocation))
            let started = Date()
            do {
                let result = TemplateTokens.neutralized(
                    try await ToolRunner.run(
                        name: name, arguments: arguments, tools: tools, callID: invocation.id, turn: turn, budget: budget,
                        relay: { continuation.yield(.inside(invocation, $0)) }))
                continuation.yield(.toolFinished(invocation, result: result, seconds: Date().timeIntervalSince(started)))
                return result
            } catch {
                // What ends the answer ends this call too, so the chat does not show it as running.
                continuation.yield(.toolFinished(invocation, result: "エラー: \(error)", seconds: Date().timeIntervalSince(started)))
                throw error
            }
        }
    }
}
