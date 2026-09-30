/// Words a file must, or must not, contain after the last turn.
public struct FileExpectation: Codable, Sendable, SchemaKeyed {
    public var path: String
    public var contains: [String]?
    public var notContains: [String]?

    enum CodingKeys: String, CodingKey, CaseIterable {
        case path, contains, notContains
    }
}
