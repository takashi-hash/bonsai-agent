/// The files and folders a scenario starts with. Paths are relative to the working folder;
/// ~/… is in the home folder (outside the working folder), {site}/… a web page served while the
/// case runs.
public struct Fixture: Codable, Sendable {
    public var files: [FixtureFile]?
    public var folders: [String]?
}
