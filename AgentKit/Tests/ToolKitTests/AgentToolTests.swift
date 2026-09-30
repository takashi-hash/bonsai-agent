import Testing
import ToolKit

/// What a tool says by default about how its calls are shown.
struct AgentToolTests {
    /// The first text argument the call must have stands for the call; with none it must have,
    /// the first text argument; a call without it shows nothing.
    @Test func aCallIsShownByItsFirstTextArgument() {
        let read = FakeTool(
            name: "read", parameters: [.optional("limit", .integer, "行数"), .optional("note", .string, "メモ"), .required("path", .string, "パス")])
        let list = FakeTool(name: "list", parameters: [.optional("path", .string, "パス")])
        let count = FakeTool(name: "count", parameters: [.required("times", .integer, "回数")])

        #expect(read.shownParameters == ["path"])
        #expect(read.shownArgument(in: ["path": .string("a.txt"), "note": .string("x")]) == "a.txt")
        #expect(list.shownArgument(in: ["path": .string("notes")]) == "notes")
        #expect(list.shownArgument(in: [:]) == nil)
        #expect(count.shownArgument(in: ["times": .integer(3)]) == nil)
    }
}
