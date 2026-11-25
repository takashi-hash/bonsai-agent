/// One message from the person and what its answer must (or should) look like.
public struct Turn: Codable, Sendable, SchemaKeyed {
    /// The working folders the person switches to before this message, the main one first
    /// (paths as in the fixture). Nil keeps them as they are.
    public var workingFolders: [String]?
    /// A result from another Mac came into the person's conversation before this turn: the model
    /// hears it in front of the next message to that conversation (this one, unless a procedure or
    /// a request takes its place), and the conversation is in peer mode from this turn on.
    public var peerResult: PeerResult?
    /// The conversation is carried over into a new one (summary and restart, as the app does when
    /// a conversation grows long) before this message. Needs a runner with a handover.
    public var compact: Bool?
    /// A fixed procedure runs in place of the message: `user` is then only the label in the trace
    /// ("/report"), and the run's summary is graded as the answer. Needs a runner with a runProcedure.
    public var procedure: ProcedureCall?
    /// A request from another Mac comes in place of the message: `user` is then the other person's
    /// text, answered in a conversation of its own. Needs a runner with a startRequest.
    public var peerRequest: PeerRequest?
    public var user: String
    public var expect: TurnExpectation?
    public var advisory: TurnExpectation?

    enum CodingKeys: String, CodingKey, CaseIterable {
        case workingFolders, peerResult, compact, procedure, peerRequest, user, expect, advisory
    }

    static let nested: [CodingKeys: ScenarioSchema] = [
        .peerResult: PeerResult.schema, .procedure: ProcedureCall.schema, .peerRequest: PeerRequest.schema,
        .expect: TurnExpectation.schema, .advisory: TurnExpectation.schema,
    ]

    /// Why the turn says things that cannot all happen, or nil: a procedure and a request from
    /// another Mac each come in place of the message, and a request is answered in a conversation
    /// of its own, which is never carried over and has no Macs to ask (requests do not chain).
    var conflict: String? {
        let asksMacs = [expect, advisory].contains { $0?.checksMacs == true }
        let rules: [(broken: Bool, problem: String)] = [
            (procedure != nil && peerRequest != nil, "procedure と peerRequest はどちらもメッセージの代わりなので、一緒に使えません"),
            (peerRequest != nil && compact == true, "peerRequest は依頼の会話で答えるので、人の会話を整理する compact とは一緒に使えません"),
            (peerRequest != nil && asksMacs, "peerRequest の会話には頼める Mac がないので、filesSentToMacs・macsNotAsked は確かめられません"),
        ]
        return rules.first(where: \.broken)?.problem
    }
}
