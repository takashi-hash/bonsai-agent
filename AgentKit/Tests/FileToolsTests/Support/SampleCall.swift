import FileTools
import Testing
import ToolKit

/// One call of a tool, for tests that check the same rule on many tools.
struct SampleCall: Sendable, CustomTestStringConvertible {
    let tool: String
    let make: @Sendable (FileWorkspace) -> any AgentTool
    let arguments: [String: ToolArguments.Value]

    init(_ tool: String, _ make: @escaping @Sendable (FileWorkspace) -> any AgentTool, _ arguments: [String: ToolArguments.Value]) {
        self.tool = tool
        self.make = make
        self.arguments = arguments
    }

    var testDescription: String { tool }

    func run(on workspace: FileWorkspace) async throws -> String {
        try await make(workspace).call(ToolArguments(arguments))
    }
}
