/// What a conversation reports while it answers one message.
public enum AgentEvent: Sendable {
    /// The next piece of the answer text.
    case text(String)
    /// The model called a tool, which is about to run (it may wait for the person's approval).
    case toolStarted(ToolInvocation)
    /// The tool finished. `result` is the text that went back to the model.
    case toolFinished(ToolInvocation, result: String, seconds: Double)
    /// Something that happened inside a running tool call: a step of the child agent it asked
    /// (passed on with ToolEventRelay).
    indirect case inside(ToolInvocation, AgentEvent)
    /// The answer is complete.
    case finished(TurnStats)
}
