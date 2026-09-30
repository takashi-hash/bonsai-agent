import Testing

@testable import AgentCore

/// How many tool calls an answer may make, what happens past that, and the limit of an answer
/// given inside another.
struct ToolCallBudgetTests {
    /// Past the limit the calls are not run and the model is told to answer; a model that goes on
    /// calling anyway is told a few times, then the answer ends.
    @Test func stopsTheCallsAfterTheLimitAndEndsAnAnswerThatGoesOnCalling() async throws {
        let budget = ToolCallBudget()
        for _ in 0..<ToolCallBudget.perTurn {
            #expect(try await budget.spend() == nil)
        }
        for _ in 0..<ToolCallBudget.patience {
            #expect(try await budget.spend()?.contains("ここまでで分かったことをユーザーに伝えて") == true)
        }
        await #expect(throws: AgentError.self) { try await budget.spend() }
    }

    /// A child agent's answer may make `perAsk` calls, each spent from the asking answer's too, so a
    /// child that goes on guessing leaves the one who asked calls to go on with.
    @Test func anAnswerInsideAnotherHasItsOwnLimitAndSpendsTheOthersCalls() async throws {
        let outer = ToolCallBudget()
        let child = ToolCallBudget(inside: outer)

        for _ in 0..<ToolCallBudget.perAsk {
            #expect(try await child.spend() == nil)
        }
        #expect(try await child.spend()?.hasPrefix("エラー: この仕事でツールを\(ToolCallBudget.perAsk)回使いました") == true)

        // The refused call was not spent outside.
        for _ in 0..<(ToolCallBudget.perTurn - ToolCallBudget.perAsk) {
            #expect(try await outer.spend() == nil)
        }
        #expect(try await outer.spend() != nil)
    }
}
