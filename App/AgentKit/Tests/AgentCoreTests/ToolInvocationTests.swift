import Testing
import ToolKit

@testable import AgentCore

/// A call made from a tool is shown the way the tool says: its name, label, symbol and the
/// argument that stands for the call.
struct ToolInvocationTests {
    @Test func aCallOfAToolIsShownAsTheToolSays() {
        let tool = EchoTool()

        let call = ToolInvocation(tool, arguments: ["text": .string("やあ"), "times": .integer(2)])

        #expect(call.name == "echo")
        #expect(call.displayName == tool.displayName)
        #expect(call.symbol == tool.symbol)
        #expect(call.shownArgument == "やあ")
    }
}
