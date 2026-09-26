import AgentCore

/// Hands over a fixed history instead of asking the model for a summary.
struct ScriptedCompactor: ConversationCompacting {
    let result: [HistoryEntry]

    func handover(from conversation: any AgentConversation, history: [HistoryEntry]) async throws -> [HistoryEntry] { result }
}
