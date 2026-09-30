import Testing

@testable import AgentCore

/// How many tool calls an answer may make, what happens past that, and the share an answer given
/// inside it may take.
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

    /// A child agent's answer: its calls are the asking answer's, and it may take half of those
    /// left, so the one who asked can always go on (a child guessing until every call was gone
    /// left the parent unable to read the file itself).
    @Test func anAnswerInsideAnotherSpendsItsCallsAndAtMostHalfOfThoseLeft() async throws {
        let outer = ToolCallBudget()
        for _ in 0..<4 { _ = try await outer.spend() }
        let child = ToolCallBudget(inside: outer)

        for _ in 0..<8 {
            #expect(try await child.spend() == nil)
        }
        #expect(try await child.spend() == "エラー: この仕事でツールを8回使いました。これ以上は使わず、ここまでで分かったことを報告してください")

        // The 8 calls were spent outside too, the refused one was not: 20 - 4 - 8 are left.
        for _ in 0..<8 {
            #expect(try await outer.spend() == nil)
        }
        #expect(try await outer.spend() != nil)
    }
}
