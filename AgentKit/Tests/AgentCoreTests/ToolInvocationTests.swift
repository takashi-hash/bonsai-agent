import Testing
import ToolKit

@testable import AgentCore

/// The argument a call is shown with: "from → to" for a move, else the path, the search words,
/// the address, the agent asked or the name read.
struct ToolInvocationTests {
    @Test func showsTheArgumentAPersonCaresAbout() {
        let move = ToolInvocation(name: "move", displayName: "移動", arguments: ["from": .string("old.txt"), "to": .string("archive")])
        let read = ToolInvocation(name: "read_file", displayName: "読む", arguments: ["path": .string("a.txt"), "start": .integer(10)])
        let search = ToolInvocation(name: "search_file_names", displayName: "探す", arguments: ["query": .string("見積")])
        let ask = ToolInvocation(name: "ask_agent", displayName: "頼む", arguments: ["agent": .string("web"), "task": .string("調べて")])
        let none = ToolInvocation(name: "list_folder", displayName: "一覧", arguments: [:])

        #expect(move.shownArgument == "old.txt → archive")
        #expect(read.shownArgument == "a.txt")
        #expect(search.shownArgument == "見積")
        #expect(ask.shownArgument == "web")
        #expect(none.shownArgument == nil)
    }
}
