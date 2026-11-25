import Foundation

/// The conversation the work runs in (`ToolCallContext.conversation`) and how its work is guarded.
/// One value, so whatever carries the conversation to where a card is asked for (FormSubmissionGuard
/// hands it across WebKit's decision) carries its rules too.
public struct ConversationScope: Sendable {
    /// Its record's id. The cards a tool asks for belong to it: they are shown with it, and 停止
    /// there declines them (ApprovalCenter).
    public let id: UUID
    /// Peer mode: the conversation holds text from the other Mac (a request it answers, or a reply
    /// that came back), so no answer in it is free of that text. The file tools stay in the working
    /// folders and ask before every change, naming the other Mac's text on the card (FileAccess),
    /// and commands and MCP tools that do more than read ask whatever their file says.
    public let peerMode: Bool
    /// How long a card waits for the person before it counts as refused: for a request from the
    /// other Mac, which runs while nobody may be watching. Nil waits as long as the person takes, as
    /// the chat does.
    public let approvalTimeout: Duration?
    /// The folder that is the conversation's own: a request from the other Mac gets its
    /// `received/<short id>/`, where its files came and its results go. Adding and rewriting files
    /// there is not asked about, even in peer mode; taking something away is (AccessRules). It never
    /// widens what the tools reach.
    public let ownFolder: URL?

    public init(id: UUID, peerMode: Bool = false, approvalTimeout: Duration? = nil, ownFolder: URL? = nil) {
        self.id = id
        self.peerMode = peerMode
        self.approvalTimeout = approvalTimeout
        self.ownFolder = ownFolder
    }
}
