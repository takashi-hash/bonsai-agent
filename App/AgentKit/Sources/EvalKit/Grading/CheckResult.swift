/// One check of one case.
public struct CheckResult: Codable, Sendable {
    public let name: String
    public let passed: Bool
    /// Required checks decide pass/fail; the others are advisory quality signals.
    public let required: Bool
    public let detail: String
}
