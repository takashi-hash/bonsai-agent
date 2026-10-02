/// Lets a running tool pass on events of its own work, such as the tool calls of the child agent it
/// asked. The conversation reports them as `AgentEvent.inside` the call, so the chat can show them
/// while the tool runs. Set by the conversation while a tool runs; outside a tool call it does nothing.
public enum ToolEventRelay {
    @TaskLocal static var relay: (@Sendable (AgentEvent) -> Void)?

    public static func pass(_ event: AgentEvent) {
        relay?(event)
    }
}
