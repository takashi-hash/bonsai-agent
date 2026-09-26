/// One entry of what the model saw in a conversation: what the person sent (with the notes the
/// app puts in front of it), what the model wrote and the tools it called in one generation pass,
/// and what each tool returned. A conversation can be started again from these entries (see
/// ModelHost.makeConversation). Plain values only, so a conversation can be saved as JSON.
public enum HistoryEntry: Codable, Sendable, Equatable {
    case user(String)
    /// One generation pass: its text and the calls it made (none in the final pass).
    case assistant(String, calls: [ToolCallRecord])
    /// What a tool returned for one of those calls.
    case tool(result: String, call: ToolCallRecord)
}
