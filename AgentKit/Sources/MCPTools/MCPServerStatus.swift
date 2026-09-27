import AgentFiles

/// What the ライブラリ window shows for one server file: the tools an agent can be given (their
/// names, `<server>-<tool>`), and what is wrong (why it gives no tools, or which of its tools
/// cannot be used).
public struct MCPServerStatus: Sendable, Equatable {
    public let definition: ServerDefinition
    public let tools: [String]
    public let problem: String?

    public init(definition: ServerDefinition, tools: [String], problem: String?) {
        self.definition = definition
        self.tools = tools
        self.problem = problem
    }
}
