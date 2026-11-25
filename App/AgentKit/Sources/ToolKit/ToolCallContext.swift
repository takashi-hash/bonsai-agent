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

    /// Whether the work runs in peer mode: in a conversation that holds the other Mac's text
    /// (`ConversationScope.peerMode`), or, from then on, in an answer that the other Mac's reply
    /// came into (ask_agent notes it in the answer's TurnRecord). The other Mac's text in the
    /// context means peer mode, wherever it came from; every rule of it reads this one property.
    public static var peerMode: Bool {
        conversation?.peerMode == true || turn?.sawText(from: .otherMac) == true
    }

    /// Where the untrusted text in the work running now came from; nil when none came in. In peer
    /// mode it is the other Mac's (in the conversation from the answer's start, or a reply that came
    /// into it), whatever else came in; otherwise a web page the answer read. What is asked after it
    /// (a change, a request to another Mac) and how the card and the refusal name it follow from
    /// this one property.
    public static var untrustedSource: UntrustedSource? {
        if peerMode { return .otherMac }
        return turn?.sawText(from: .webPage) == true ? .webPage : nil
    }
}
