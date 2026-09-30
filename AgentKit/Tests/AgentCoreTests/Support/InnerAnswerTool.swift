import ToolKit

@testable import AgentCore

/// Stands in for a tool that gives an answer inside its call (ask_agent): makes that answer's
/// budget the way ToolDispatcher does and tries `calls` calls (until the budget ends the answer),
/// returning how many were allowed.
struct InnerAnswerTool: AgentTool {
    let name = "inner_answer"
    let description = "中で別の回答を動かす"
    let parameters: [ToolParameter] = []
    let calls: Int

    func call(_ arguments: ToolArguments) async throws -> String {
        let budget = ToolCallBudget(inside: ToolCallBudget.current)
        var allowed = 0
        do {
            for _ in 0..<calls where try await budget.spend() == nil {
                allowed += 1
            }
        } catch {}
        return "\(allowed)"
    }
}
