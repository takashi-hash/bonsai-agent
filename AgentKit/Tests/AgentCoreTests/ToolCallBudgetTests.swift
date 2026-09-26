import Testing

@testable import AgentCore

struct ToolCallBudgetTests {
    @Test func stopsTheCallsAfterTheLimitAndTellsTheModelToAnswer() async {
        let budget = ToolCallBudget()
        for _ in 0..<ToolCallBudget.perTurn {
            #expect(await budget.spend() == nil)
        }
        #expect(await budget.spend()?.contains("ここまでで分かったことをユーザーに伝えて") == true)
    }
}
