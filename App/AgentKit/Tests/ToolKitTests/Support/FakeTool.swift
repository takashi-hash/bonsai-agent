import ToolKit

/// A tool whose definition a test can set freely.
struct FakeTool: AgentTool {
    var name: String
    var description = "テスト用"
    var parameters: [ToolParameter] = []

    func call(_ arguments: ToolArguments) async throws -> String { "" }
}
