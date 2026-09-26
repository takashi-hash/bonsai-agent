import Testing
import ToolKit

struct ToolArgumentsTests {
    @Test func readsTypedValues() throws {
        let arguments = ToolArguments(["s": .string("a"), "i": .integer(3)])
        #expect(try arguments.string("s") == "a")
        #expect(try arguments.integer("i") == 3)
    }

    @Test func defaultsApplyOnlyWhenMissing() throws {
        let arguments = ToolArguments(["given": .string("x"), "empty": .null])
        #expect(try arguments.string("given", default: "d") == "x")
        #expect(try arguments.string("missing", default: "d") == "d")
        #expect(try arguments.string("empty", default: "d") == "d")
        #expect(throws: ToolError.wrongType(argument: "given", expected: .integer)) {
            try arguments.integer("given", default: 1)
        }
    }

    @Test func missingOrNullThrows() {
        let arguments = ToolArguments(["x": .null])
        #expect(throws: ToolError.missingArgument("y")) { try arguments.string("y") }
        #expect(throws: ToolError.missingArgument("x")) { try arguments.string("x") }
        #expect(!arguments.contains("x"))
    }

    @Test func wrongTypeThrows() {
        let arguments = ToolArguments(["s": .string("3")])
        #expect(throws: ToolError.wrongType(argument: "s", expected: .integer)) { try arguments.integer("s") }
    }
}
