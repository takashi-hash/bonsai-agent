import AgentCore
import ToolKit

/// Everything that happened in one turn: the answer, every tool call with its arguments and
/// result (a child agent's calls too, so they are graded like the parent's), timing and token
/// counts. Saved to traces.jsonl so any run can be inspected later.
public struct TurnTrace: Codable, Sendable {
    public struct ToolCall: Codable, Sendable {
        public let name: String
        public let arguments: [String: ToolArguments.Value]
        public let result: String
        public let seconds: Double
        /// For a call a child agent made: the parent's call it ran inside (ask_agent).
        public var inside: String? = nil
    }

    public var user: String
    /// When the conversation was carried over before this turn: the note the new one started from
    /// (the summary), to judge what it kept.
    public var handover: String?
    /// For a turn that ran a procedure in place of a message: its name. The answer is then the
    /// run's summary, and the turn has no tool calls of its own.
    public var procedure: String?
    public var answer = ""
    public var toolCalls: [ToolCall] = []
    public var passes: [PassStats] = []
    public var firstTextSeconds: Double?
    public var totalSeconds = 0.0
    public var error: String?

    public init(user: String) {
        self.user = user
    }
}
