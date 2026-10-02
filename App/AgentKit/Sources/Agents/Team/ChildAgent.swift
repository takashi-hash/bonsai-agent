import AgentCore
import AgentFiles

/// A child agent that can be asked: its definition (what the screen shows), the skills it may read,
/// and what its conversation starts with (checked by Team).
public struct ChildAgent: Sendable {
    /// Starts a new conversation with a child for one task (in tests, a scripted one).
    typealias Start = @Sendable (ChildAgent) async throws -> any AgentConversation

    public let definition: AgentDefinition
    public let skills: [SkillDefinition]
    let setup: AgentSetup

    public var name: String { definition.name }
    public var description: String { definition.description }
}
