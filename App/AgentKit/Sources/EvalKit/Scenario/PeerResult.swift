/// A result from another Mac that came into the conversation before a turn's message, as one comes
/// back to this Mac (the A side): the Mac `from` was asked `task` and sent `reply`. The model hears
/// both with the message, and the conversation is in peer mode from then on.
public struct PeerResult: Codable, Sendable, SchemaKeyed {
    public var from: String
    public var task: String
    public var reply: String

    enum CodingKeys: String, CodingKey, CaseIterable {
        case from, task, reply
    }
}
