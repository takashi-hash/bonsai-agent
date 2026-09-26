/// One message from the person and what its answer must (or should) look like.
public struct Turn: Codable, Sendable {
    /// The working folders the person switches to before this message, the main one first
    /// (paths as in the fixture). Nil keeps them as they are.
    public var workingFolders: [String]?
    /// The conversation is carried over into a new one (summary and restart, as the app does when
    /// a conversation grows long) before this message. Needs a runner with a handover.
    public var compact: Bool?
    public var user: String
    public var expect: TurnExpectation?
    public var advisory: TurnExpectation?
}
