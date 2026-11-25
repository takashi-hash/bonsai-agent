/// What a conversation reports while it answers one message.
public enum AgentEvent: Sendable {
    /// The model has other work first (another conversation's answer, a procedure run), so the
    /// answer waits its turn (ModelQueue): 順番待ち. Comes first or not at all; the next event means
    /// the answer has started.
    case waitingForModel
    /// The model is reading what it was given before it writes (the message, or a tool's result):
    /// `done` of `of` new tokens. A long read reports after each chunk the library reads (512 tokens,
    /// about 4.5 s on Bonsai 2); every read ends with `done == of`, a short one with only that.
    case reading(done: Int, of: Int)
    /// The next piece of the answer text.
    case text(String)
    /// The model called a tool, which is about to run (it may wait for the person's approval).
    case toolStarted(ToolInvocation)
    /// The tool finished. `result` is the text that went back to the model (with the chat
    /// template's marks broken, TemplateTokens).
    case toolFinished(ToolInvocation, result: String, seconds: Double)
    /// Something that happened inside a running tool call: a step of the child agent it asked
    /// (passed on with ToolEventRelay).
    indirect case inside(ToolInvocation, AgentEvent)
    /// The answer is complete.
    case finished(TurnStats)
}
