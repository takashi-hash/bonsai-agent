import AgentCore
import Testing
import ToolKit

@testable import AgentUI

struct ToolCallSummaryTests {
    @Test func aFinishedCallAddsTheFirstLineOfTheResult() {
        let call = ToolInvocation(name: "read_file", displayName: "読む", arguments: ["path": .string("a.txt")], shownArgument: "a.txt")
        #expect(ToolCallSummary.finished(call, result: "［a.txt］全3文字\n本文") == "a.txt → ［a.txt］全3文字")
        #expect(ToolCallSummary.finished(call, result: "") == "a.txt")
    }
}
