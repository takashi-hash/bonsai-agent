/// A result from another Mac that came into the conversation before a turn's message, as one comes
/// back to this Mac (the A side): the Mac `from` was asked `task` and sent `reply`, with `files`, the
/// received files as the tools read their paths, put there by the fixture (ReceivedFiles: where the
/// app saves them). The model hears all of it with the message, in the app's notes (AskingNote), and
/// the conversation is in peer mode from then on.
public struct PeerResult: Codable, Sendable, SchemaKeyed {
    public var from: String
    public var task: String
    public var reply: String
    public var files: [String]?

    enum CodingKeys: String, CodingKey, CaseIterable {
        case from, task, reply, files
    }
}
