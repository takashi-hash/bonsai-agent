import Foundation

/// The tool call that is running, set by the conversation while a tool runs. The tools of a child
/// agent, which runs inside a call of its parent, see that outer call and its answer.
public enum ToolCallContext {
    /// The call the person sees in the chat; what a tool records under it (for example the
    /// changes it made) is what that row's 元に戻す takes back.
    @TaskLocal public static var callID: UUID?

    /// The answer the call belongs to, shared by every call in it.
    @TaskLocal public static var turn: TurnRecord?
}
