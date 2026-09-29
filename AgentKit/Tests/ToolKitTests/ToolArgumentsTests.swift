import Testing
import ToolKit

struct ToolArgumentsTests {
    @Test func readsTypedValues() throws {
        let arguments = ToolArguments(["s": .string("a"), "i": .integer(3)])
        #expect(try arguments.string("s") == "a")
        #expect(try arguments.integer("i") == 3)
    }

    /// Numbers, booleans, objects and arrays, also as a model tends to write them: an integer for
    /// a number, the word for a boolean, JSON text for an object or array.
    @Test func readsNumbersBooleansObjectsAndArraysAsWritten() throws {
        let arguments = ToolArguments([
            "n": .number(1.5), "i": .integer(2), "b": .boolean(false), "word": .string("True"),
            "o": .object(["a": .integer(1)]), "text": .string(#"{"a": [1, "x"]}"#), "list": .array([.string("x")]),
        ])
        #expect(try arguments.number("n") == 1.5)
        #expect(try arguments.number("i") == 2)
        #expect(try arguments.boolean("b") == false)
        #expect(try arguments.boolean("word") == true)
        #expect(try arguments.object("o") == ["a": .integer(1)])
        #expect(try arguments.object("text") == ["a": .array([.integer(1), .string("x")])])
        #expect(try arguments.array("list") == [.string("x")])
        #expect(throws: ToolError.wrongType(argument: "n", expected: .boolean)) { try arguments.boolean("n") }
        #expect(throws: ToolError.wrongType(argument: "word", expected: .object)) { try arguments.object("word") }
        #expect(throws: ToolError.wrongType(argument: "o", expected: .array)) { try arguments.array("o") }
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
