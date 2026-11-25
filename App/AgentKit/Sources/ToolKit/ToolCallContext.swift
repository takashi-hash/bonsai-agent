import Foundation

/// The tool call that is running and what it belongs to: its call and answer, set by the
/// conversation while a tool runs, and the chat's conversation, set by the screen around the work
/// it starts. The tools of a child agent, which runs inside a call of its parent, see that outer
/// call, its answer and its conversation.
public enum ToolCallContext {
    /// The call the person sees in the chat; what a tool records under it (for example the
    /// changes it made) is what that row's 元に戻す takes back.
    @TaskLocal public static var callID: UUID?

    /// The answer the call belongs to, shared by every call in it.
    @TaskLocal public static var turn: TurnRecord?

    /// The conversation the work runs in, set around each answer and procedure run: the cards a
    /// tool asks for belong to it, and its rules (peer mode, how long a card waits) hold for the work.
    @TaskLocal public static var conversation: ConversationScope?

    /// Whether the work runs in a conversation in peer mode (`ConversationScope.peerMode`); off
    /// outside any conversation.
    public static var peerMode: Bool {
        conversation?.peerMode == true
    }
}
