import AgentCore
import Foundation

/// Sends one message and records what comes back as a `TurnTrace`.
public enum TurnRecorder {
    /// Gives up after `timeout` seconds; the trace then carries a timeout error.
    public static func record(
        _ conversation: any AgentConversation, user: String, timeout: Double = 300
    ) async -> TurnTrace {
        let start = Date()
        let recording = Task { () -> TurnTrace in
            var trace = TurnTrace(user: user)
            do {
                for try await event in conversation.send(user) {
                    switch event {
                    case .text(let piece):
                        if trace.firstTextSeconds == nil, !piece.allSatisfy(\.isWhitespace) {
                            trace.firstTextSeconds = Date().timeIntervalSince(start)
                        }
                        trace.answer += piece
                    case .toolStarted:
                        break
                    case .toolFinished(let call, let result, let seconds):
                        trace.toolCalls.append(
                            TurnTrace.ToolCall(name: call.name, arguments: call.arguments, result: result, seconds: seconds))
                    case .inside(let outer, .toolFinished(let call, let result, let seconds)):
                        trace.toolCalls.append(
                            TurnTrace.ToolCall(
                                name: call.name, arguments: call.arguments, result: result, seconds: seconds, inside: outer.name))
                    case .inside:
                        break
                    case .finished(let stats):
                        trace.passes = stats.passes
                    }
                }
            } catch {
                trace.error = "\(error)"
            }
            return trace
        }
        let watchdog = Task {
            try await Task.sleep(for: .seconds(timeout))
            recording.cancel()
        }
        var trace = await recording.value
        watchdog.cancel()
        trace.totalSeconds = Date().timeIntervalSince(start)
        if trace.totalSeconds >= timeout {
            trace.error = "timeout after \(Int(timeout)) s"
        }
        return trace
    }
}
