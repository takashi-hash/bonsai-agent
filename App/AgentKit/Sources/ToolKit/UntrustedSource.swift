/// Where text nobody here vetted came from (ToolCallContext.untrustedSource). A change after it is
/// asked about, and the card and the refusal name it (FileAccess).
public enum UntrustedSource: Sendable, Equatable {
    /// A web page or search result, or a child's answer, which may repeat one.
    case webPage
    /// The other Mac: the conversation holds a request or a reply from it, or a reply came back
    /// into this answer (ask_agent). Either way the work runs in peer mode.
    case otherMac
}
