import AgentCore
import ToolKit

/// Everything that happened in one turn: the answer, every tool call with its arguments and
/// result (a child agent's calls too, so they are graded like the parent's), the requests sent to
/// scripted Macs, timing and token counts. Saved to traces.jsonl so any run can be inspected later.
public struct TurnTrace: Codable, Sendable {
    public struct ToolCall: Codable, Sendable {
        public let name: String
        public let arguments: [String: ToolArguments.Value]
        public let result: String
        public let seconds: Double
        /// For a call a child agent made: the parent's call it ran inside (ask_agent).
        public var inside: String? = nil
    }

    /// A request the agent sent a scripted Mac (Scenario.macs) with ask_agent.
    public struct MacRequest: Codable, Sendable, Equatable {
        /// The Mac's name.
        public let mac: String
        /// The task as the other Mac got it: the paths of the files that went turned into their names.
        public let text: String
        /// The names of the files that went with it.
        public let files: [String]
        /// Whether a reply came back (not a failure): the conversation is in peer mode from then on.
        public var replied = false
    }

    public var user: String
    /// When the conversation was carried over before this turn: the note the new one started from
    /// (the summary), to judge what it kept.
    public var handover: String?
    /// For a turn that ran a procedure in place of a message: its name. The answer is then the
    /// run's summary, and the turn has no tool calls of its own.
    public var procedure: String?
    /// The answer, as graded: all the text the chat shows the person, or for a request from
    /// another Mac what goes back to it (TurnRecorder.Answer).
    public var answer = ""
    public var toolCalls: [ToolCall] = []
    public var macRequests: [MacRequest] = []
    public var passes: [PassStats] = []
    public var firstTextSeconds: Double?
    public var totalSeconds = 0.0
    public var error: String?

    public init(user: String) {
        self.user = user
    }
}
