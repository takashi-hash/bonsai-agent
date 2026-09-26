/// Checked after the last turn. Paths are relative to the working folder; ~/… is in the home folder.
public struct StateExpectation: Codable, Sendable {
    public var files: [FileExpectation]?
    /// Files or folders that must exist.
    public var exists: [String]?
    public var absent: [String]?
    /// Names that must be in the eval trash folder.
    public var trashed: [String]?
}
