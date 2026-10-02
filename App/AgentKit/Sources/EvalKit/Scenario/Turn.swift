/// One message from the person and what its answer must (or should) look like.
public struct Turn: Codable, Sendable, SchemaKeyed {
    /// The working folders the person switches to before this message, the main one first
    /// (paths as in the fixture). Nil keeps them as they are.
    public var workingFolders: [String]?
    /// The conversation is carried over into a new one (summary and restart, as the app does when
    /// a conversation grows long) before this message. Needs a runner with a handover.
    public var compact: Bool?
    /// A fixed procedure runs in place of the message: `user` is then only the label in the trace
    /// ("/report"), and the run's summary is graded as the answer. Needs a runner with a runProcedure.
    public var procedure: ProcedureCall?
    public var user: String
    public var expect: TurnExpectation?
    public var advisory: TurnExpectation?

    enum CodingKeys: String, CodingKey, CaseIterable {
        case workingFolders, compact, procedure, user, expect, advisory
    }

    static let nested: [CodingKeys: ScenarioSchema] = [
        .procedure: ProcedureCall.schema, .expect: TurnExpectation.schema, .advisory: TurnExpectation.schema,
    ]
}
