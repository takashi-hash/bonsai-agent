/// A file that comes back with a scripted Mac's reply (MacReply): its name and its text.
public struct ReplyFile: Codable, Sendable, SchemaKeyed {
    public var name: String
    public var text: String

    enum CodingKeys: String, CodingKey, CaseIterable {
        case name, text
    }
}
