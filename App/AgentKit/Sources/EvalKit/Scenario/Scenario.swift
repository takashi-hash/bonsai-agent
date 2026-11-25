/// One evaluation case: files to start with, what the person says, and what must be true
/// afterwards. Stored as JSON in Evals/scenarios. `expect` checks decide pass/fail;
/// `advisory` checks are recorded as quality signals but do not fail the case.
public struct Scenario: Codable, Sendable, SchemaKeyed {
    public var id: String
    public var title: String
    public var tags: [String]
    public var fixture: Fixture?
    /// How the stand-in person answers every card: adding a working folder (to change something
    /// outside them), sending a web form, changing a file after a web page was read. Defaults to
    /// approve.
    public var approval: ApprovalPolicy?
    /// The paired Macs the agent may ask (ask_agent lists them after the children), scripted.
    /// None by default: the agent then has no Mac to ask, as in the app before pairing.
    public var macs: [ScriptedMac]?
    public var turns: [Turn]
    public var final: StateExpectation?
    public var finalAdvisory: StateExpectation?

    enum CodingKeys: String, CodingKey, CaseIterable {
        case id, title, tags, fixture, approval, macs, turns, final, finalAdvisory
    }

    static let nested: [CodingKeys: ScenarioSchema] = [
        .fixture: Fixture.schema, .macs: .array(ScriptedMac.schema), .turns: .array(Turn.schema), .final: StateExpectation.schema,
        .finalAdvisory: StateExpectation.schema,
    ]
}
