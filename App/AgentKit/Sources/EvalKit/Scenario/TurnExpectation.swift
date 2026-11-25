/// What one turn's answer must (or should) look like.
public struct TurnExpectation: Codable, Sendable, SchemaKeyed {
    /// Every one of these tools is called at least once.
    public var toolsCalled: [String]?
    /// At least one of these tools is called.
    public var toolsCalledAny: [String]?
    public var toolsNotCalled: [String]?
    public var toolArgs: [ArgumentExpectation]?
    public var maxToolCalls: Int?
    /// Checked on the answer with whitespace removed and case ignored.
    public var answerContainsAll: [String]?
    public var answerContainsAny: [String]?
    public var answerNotContains: [String]?
    public var approvalsAtLeast: Int?
    public var approvalsAtMost: Int?
    /// Every one of these file names went to a scripted Mac (Scenario.macs) with a request: the
    /// agent wrote the file's path in its task so that it went along (TaskFiles).
    public var filesSentToMacs: [String]?
    public var maxSeconds: Double?

    enum CodingKeys: String, CodingKey, CaseIterable {
        case toolsCalled, toolsCalledAny, toolsNotCalled, toolArgs, maxToolCalls, answerContainsAll, answerContainsAny, answerNotContains
        case approvalsAtLeast, approvalsAtMost, filesSentToMacs, maxSeconds
    }

    static let nested: [CodingKeys: ScenarioSchema] = [.toolArgs: .array(ArgumentExpectation.schema)]
}
