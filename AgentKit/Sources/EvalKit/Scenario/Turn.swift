/// One message from the person and what its answer must (or should) look like.
public struct Turn: Codable, Sendable {
    /// The working folders the person switches to before this message, the main one first
    /// (paths as in the fixture). Nil keeps them as they are.
    public var workingFolders: [String]?
    public var user: String
    public var expect: TurnExpectation?
    public var advisory: TurnExpectation?
}
