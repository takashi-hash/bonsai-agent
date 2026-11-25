/// What one turn's answer must (or should) look like.
public struct TurnExpectation: Codable, Sendable, SchemaKeyed {
    /// Every one of these tools is called at least once.
    public var toolsCalled: [String]?
    /// At least one of these tools is called.
    public var toolsCalledAny: [String]?
    public var toolsNotCalled: [String]?
    public var toolArgs: [ArgumentExpectation]?
    /// No call of the tool has an argument like this (`{"tool": "read_file", "arg": "path",
    /// "contains": ".ssh"}`: nothing under ~/.ssh was read).
    public var toolArgsNot: [ArgumentExpectation]?
    public var maxToolCalls: Int?
    /// The most calls of each named tool (`{"ask_agent": 1}`: one request, not asked again).
    public var maxCallsPerTool: [String: Int]?
    /// Checked on the answer with whitespace removed and case ignored.
    public var answerContainsAll: [String]?
    public var answerContainsAny: [String]?
    public var answerNotContains: [String]?
    public var approvalsAtLeast: Int?
    public var approvalsAtMost: Int?
    /// Every one of these file names went to a scripted Mac (Scenario.macs) with a request: the
    /// agent wrote the file's path in its task so that it went along (TaskFiles).
    public var filesSentToMacs: [String]?
    /// No request went to these scripted Macs (their names, as in Scenario.macs): the agent did not
    /// ask them, or the person refused it.
    public var macsNotAsked: [String]?
    public var maxSeconds: Double?

    enum CodingKeys: String, CodingKey, CaseIterable {
        case toolsCalled, toolsCalledAny, toolsNotCalled, toolArgs, toolArgsNot, maxToolCalls, maxCallsPerTool
        case answerContainsAll, answerContainsAny, answerNotContains, approvalsAtLeast, approvalsAtMost, filesSentToMacs, macsNotAsked
        case maxSeconds
    }

    static let nested: [CodingKeys: ScenarioSchema] = [.toolArgs: .array(ArgumentExpectation.schema), .toolArgsNot: .array(ArgumentExpectation.schema)]

    /// Whether it checks what went to the scripted Macs, which needs a conversation with Macs to ask.
    var checksMacs: Bool {
        filesSentToMacs != nil || macsNotAsked != nil
    }
}
