/// Carries a conversation that has grown long over into a new one: asks the running conversation
/// for a summary and returns the history the new conversation starts from (a few hundred tokens
/// instead of tens of thousands). What is asked and how the summary is handed over is the agent's
/// business (Agents); the screen and the evals only call this.
public protocol ConversationCompacting: Sendable {
    /// - conversation: the one to sum up, still running; it writes the summary itself.
    /// - history: what it saw (the record's history), for keeping the last turn as it was.
    /// - peerMode: it holds text from another Mac, which the summary keeps apart, marked as
    ///   information only.
    func handover(from conversation: any AgentConversation, history: [HistoryEntry], peerMode: Bool) async throws -> [HistoryEntry]
}
