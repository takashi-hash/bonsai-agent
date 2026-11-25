/// A request from another Mac that a turn delivers in place of the person's message, as this Mac
/// answers one (the B side): the turn's `user` is the other person's text, `from` the sender's
/// name, and `files` the attached files as the tools read their paths, put there by the fixture
/// (ReceivedFiles: where the app saves them). It runs in a conversation of its own, in peer mode,
/// with its `received/<8 hex digits>/` as its own folder (the folder of its files, or a new one in
/// the main working folder when it has none), where adding and rewriting files is not asked about,
/// as in the app.
public struct PeerRequest: Codable, Sendable, SchemaKeyed {
    public var from: String
    public var files: [String]?

    enum CodingKeys: String, CodingKey, CaseIterable {
        case from, files
    }
}
