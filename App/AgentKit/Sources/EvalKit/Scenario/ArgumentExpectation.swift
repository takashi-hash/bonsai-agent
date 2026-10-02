/// A string argument some call of `tool` must have had.
public struct ArgumentExpectation: Codable, Sendable, SchemaKeyed {
    public var tool: String
    public var arg: String
    public var equals: String?
    public var contains: String?

    enum CodingKeys: String, CodingKey, CaseIterable {
        case tool, arg, equals, contains
    }
}
