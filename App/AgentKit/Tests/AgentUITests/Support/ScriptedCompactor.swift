import AgentCore

/// Hands over a fixed history instead of asking the model for a summary. With a `delay`, the
/// handover takes that long, so a test can look at the screen before it is done (the handover
/// task may otherwise run before the test resumes after the answer). With `asked`, it keeps
/// whether each handover was asked for in peer mode.
struct ScriptedCompactor: ConversationCompacting {
    let result: [HistoryEntry]
    var delay: Duration? = nil
    var asked: PeerModes? = nil

    func handover(from conversation: any AgentConversation, history: [HistoryEntry], peerMode: Bool) async throws -> [HistoryEntry] {
        await asked?.add(peerMode)
        if let delay { try await Task.sleep(for: delay) }
        return result
    }
}

