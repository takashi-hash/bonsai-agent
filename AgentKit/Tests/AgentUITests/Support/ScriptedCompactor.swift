import AgentCore

/// Hands over a fixed history instead of asking the model for a summary. With a `delay`, the
/// handover takes that long, so a test can look at the screen before it is done (the handover
/// task may otherwise run before the test resumes after the answer).
struct ScriptedCompactor: ConversationCompacting {
    let result: [HistoryEntry]
    var delay: Duration? = nil

    func handover(from conversation: any AgentConversation, history: [HistoryEntry]) async throws -> [HistoryEntry] {
        if let delay { try await Task.sleep(for: delay) }
        return result
    }
}
