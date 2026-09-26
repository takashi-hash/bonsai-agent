import ToolKit

/// A tool that only has a name, standing in for a real one of that name.
struct NamedTool: AgentTool {
    let name: String
    let description = "テスト用"
    let parameters: [ToolParameter] = []

    func call(_ arguments: ToolArguments) async throws -> String { "" }
}
