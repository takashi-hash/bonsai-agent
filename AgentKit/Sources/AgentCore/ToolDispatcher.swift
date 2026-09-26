import Foundation
import MLXLMCommon
import ToolKit

/// Runs the tools the model calls during a turn and reports each call as events.
/// This is the handler ChatSession calls between generation passes.
struct ToolDispatcher: Sendable {
    let tools: [String: any AgentTool]

    init(tools: [any AgentTool]) {
        self.tools = Dictionary(uniqueKeysWithValues: tools.map { ($0.name, $0) })
    }

    /// Made once per answer, so each answer has its own ToolCallBudget and TurnRecord (a child
    /// agent's answer uses those of the answer it runs in; see ToolRunner).
    func handler(reporting continuation: AnswerStream.Continuation) -> @Sendable (ToolCall) async throws -> String {
        let tools = self.tools
        let budget = ToolCallBudget()
        let turn = TurnRecord()
        return { call in
            let name = call.function.name
            let arguments = ToolCallArguments.decode(call.function.arguments)
            let tool = tools[name]
            let invocation = ToolInvocation(
                name: name, displayName: tool?.displayName ?? name, symbol: tool?.symbol ?? "questionmark",
                arguments: arguments.values)
            continuation.yield(.toolStarted(invocation))
            let started = Date()
            let result = await ToolRunner.run(
                name: name, arguments: arguments, tools: tools, callID: invocation.id, turn: turn, budget: budget,
                relay: { continuation.yield(.inside(invocation, $0)) })
            continuation.yield(.toolFinished(invocation, result: result, seconds: Date().timeIntervalSince(started)))
            return result
        }
    }
}
