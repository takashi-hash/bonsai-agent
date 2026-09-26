import FileTools
import ToolKit

/// The outcome of one scenario run (one trial).
public struct CaseResult: Codable, Sendable {
    public let scenarioID: String
    public let title: String
    public let tags: [String]
    public let trial: Int
    /// True when every required check passed.
    public let passed: Bool
    public let checks: [CheckResult]
    public let turns: [TurnTrace]
    /// What the tools asked the person to allow (adding a working folder, sending a form, changing a
    /// file after a web page was read).
    public let approvals: [ApprovalRequest]
    /// Every change the tools made, oldest first.
    public let changes: [Change]
    public let seconds: Double
}
