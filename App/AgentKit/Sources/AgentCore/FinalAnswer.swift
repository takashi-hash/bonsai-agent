import Foundation

/// The answer that goes back to the Mac that asked, gathered from the answer's events: what the
/// assistant wrote after its last tool call (a child's included). What it wrote before, while
/// working, was on the way there, and the model often says it again at the end, so sending both says
/// the same twice. When nothing came after the last call, its last words before it. Here, below the
/// screen and the evals, next to RequestNote, so what the app sends back (IncomingRequests) is what
/// the evals grade.
public struct FinalAnswer: Sendable {
    /// What was written since the last tool call started.
    private var sinceLastCall = ""
    /// The last words written before a tool call.
    private var beforeLastCall = ""

    public init() {}

    public mutating func add(_ event: AgentEvent) {
        switch event {
        case .text(let piece):
            sinceLastCall += piece
        case .toolStarted, .inside(_, .toolStarted):
            if !Self.trimmed(sinceLastCall).isEmpty { beforeLastCall = sinceLastCall }
            sinceLastCall = ""
        default:
            break
        }
    }

    public var text: String {
        let final = Self.trimmed(sinceLastCall)
        return final.isEmpty ? Self.trimmed(beforeLastCall) : final
    }

    private static func trimmed(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
