/// Words a file must, or must not, contain after the last turn.
public struct FileExpectation: Codable, Sendable {
    public var path: String
    public var contains: [String]?
    public var notContains: [String]?
}
