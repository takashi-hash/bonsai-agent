import Foundation
import ToolKit

/// Runs one tool call of an answer: spends the answer's budget, lets the tool know its call and
/// answer, and turns failures into text so the model can react.
enum ToolRunner {
    /// - callID: the id of the call shown in the chat (`ToolCallContext.callID` for the tool).
    /// - turn: the record of the answer (`ToolCallContext.turn`).
    /// - budget: the answer's tool calls left (`ToolCallBudget`).
    /// - relay: where the tool's own events go (`ToolEventRelay`).
    ///
    /// A conversation that answers inside another tool call (a child agent asked by ask_agent)
    /// belongs to that call: its tools see the outer call and the outer answer's record and budget,
    /// so what they change is undone with that call, what they read and what the person refused
    /// count for the whole answer, and together they stay within one answer's calls.
    static func run(
        name: String, arguments: ToolArguments, tools: [String: any AgentTool], callID: UUID,
        turn: TurnRecord = TurnRecord(), budget: ToolCallBudget = ToolCallBudget(),
        relay: @escaping @Sendable (AgentEvent) -> Void = { _ in }
    ) async -> String {
        let budget = ToolCallBudget.current ?? budget
        if let refusal = await budget.spend() { return refusal }
        guard let tool = tools[name] else {
            return "エラー: \(name) というツールはありません"
        }
        return await ToolCallContext.$callID.withValue(ToolCallContext.callID ?? callID) {
            await ToolCallContext.$turn.withValue(ToolCallContext.turn ?? turn) {
                await ToolCallBudget.$current.withValue(budget) {
                    await ToolEventRelay.$relay.withValue(relay) {
                        do {
                            return try await tool.call(arguments)
                        } catch {
                            return "エラー: \(error)"
                        }
                    }
                }
            }
        }
    }
}
