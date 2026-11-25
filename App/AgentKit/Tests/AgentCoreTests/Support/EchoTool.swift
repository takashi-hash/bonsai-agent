import ToolKit

/// Returns its `text` argument; fails when it is missing.
struct EchoTool: AgentTool {
    let name = "echo"
    var description = "文字をそのまま返す"
    let parameters: [ToolParameter] = [
        .required("text", .string, "返す文字"),
        .optional("times", .integer, "回数"),
    ]

    func call(_ arguments: ToolArguments) async throws -> String { try arguments.string("text") }
}
