import AgentCore
import Testing

@testable import AgentUI

struct ToolCallSummaryTests {
    @Test func movesAreShownAsFromTo() {
        let move = ToolInvocation(name: "move", displayName: "移動", arguments: ["from": .string("old.txt"), "to": .string("archive")])
        #expect(ToolCallSummary.argument(of: move) == "old.txt → archive")
    }

    @Test func otherwiseThePathOrTheSearchWords() {
        let read = ToolInvocation(name: "read_file", displayName: "読む", arguments: ["path": .string("a.txt"), "start": .integer(10)])
        let search = ToolInvocation(name: "search_file_names", displayName: "探す", arguments: ["query": .string("見積")])
        let ask = ToolInvocation(name: "ask_agent", displayName: "頼む", arguments: ["agent": .string("web"), "task": .string("調べて")])
        #expect(ToolCallSummary.argument(of: read) == "a.txt")
        #expect(ToolCallSummary.argument(of: search) == "見積")
        #expect(ToolCallSummary.argument(of: ask) == "web")
    }

    @Test func aFinishedCallAddsTheFirstLineOfTheResult() {
        let call = ToolInvocation(name: "read_file", displayName: "読む", arguments: ["path": .string("a.txt")])
        #expect(ToolCallSummary.finished(call, result: "［a.txt］全3文字\n本文") == "a.txt → ［a.txt］全3文字")
    }
}
