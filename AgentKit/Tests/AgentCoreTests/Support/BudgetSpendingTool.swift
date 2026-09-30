import ToolKit

@testable import AgentCore

/// Spends one call from the budget it finds while it runs (`ToolCallBudget.current`), as the
/// answer of a child agent it asked would.
struct BudgetSpendingTool: AgentTool {
    let name = "spend"
    let description = "実行中の回答の回数を 1 回使う"
    let parameters: [ToolParameter] = []

    func call(_ arguments: ToolArguments) async throws -> String {
        _ = try await ToolCallBudget.current?.spend()
        return "使った"
    }
}
