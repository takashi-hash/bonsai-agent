import AgentCore
import ToolKit

/// What an agent's conversation starts with: its instructions and tools. The same value starts the
/// conversation and is measured for how heavy that start is (AgentEval), so the two cannot drift apart.
public struct AgentSetup: Sendable {
    public let name: String
    public let instructions: String
    public let tools: [any AgentTool]

    public init(name: String, instructions: String, tools: [any AgentTool]) {
        self.name = name
        self.instructions = instructions
        self.tools = tools
    }

    func start(on host: ModelHost, history: [HistoryEntry] = [], saved: SavedCache? = nil) async throws -> Conversation {
        try await host.makeConversation(tools: tools, instructions: instructions, history: history, saved: saved)
    }
}
