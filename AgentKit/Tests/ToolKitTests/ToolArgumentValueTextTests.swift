import Testing
import ToolKit

/// Cards, traces and checks show a value as one line.
struct ToolArgumentValueTextTests {
    @Test func writesEachKindAsJSONDoesExceptAPlainString() {
        #expect(ToolArguments.Value.string("a b").text == "a b")
        #expect(ToolArguments.Value.integer(3).text == "3")
        #expect(ToolArguments.Value.number(1.5).text == "1.5")
        #expect(ToolArguments.Value.boolean(true).text == "true")
        #expect(ToolArguments.Value.null.text == "null")
        #expect(ToolArguments.Value.object(["b": .array([.integer(1), .string("x/y")]), "a": .null]).text == #"{"a":null,"b":[1,"x/y"]}"#)
    }
}
