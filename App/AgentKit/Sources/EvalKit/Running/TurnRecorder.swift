import AgentCore
import Foundation

/// Records one turn as a `TurnTrace`: a message sent to the conversation, or a procedure run in
/// its place. Gives up after `timeout` seconds; the trace then carries a timeout error.
public enum TurnRecorder {
    /// How long one turn may take, in seconds, unless the caller says otherwise.
    public static let defaultTimeout: Double = 300

    /// Which of the text the answer wrote the trace keeps as its answer, the one graded.
    public enum Answer: Sendable {
        /// All of it, as the chat shows it to the person.
        case shown
        /// What goes back to the Mac that asked (FinalAnswer, as the app sends it): for a request
        /// from another Mac.
        case returned
    }

    /// Sends one message and records what comes back.
    public static func record(
        _ conversation: any AgentConversation, user: String, timeout: Double = defaultTimeout, answer: Answer = .shown
    ) async -> TurnTrace {
        await record(TurnTrace(user: user), timeout: timeout) { trace, start in
            var returned = answer == .returned ? FinalAnswer() : nil
            defer { if let returned { trace.answer = returned.text } }
            for try await event in conversation.send(user) {
                returned?.add(event)
                switch event {
                case .waitingForModel, .reading, .askedMac:
                    break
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
        }
    }

    /// Runs a procedure in place of a message and records what it ended with: the summary stands
    /// as the answer, so the turn is graded like any other. `user` is only the label ("/report").
    public static func record(
        procedure: String, user: String, timeout: Double,
        run: @escaping @Sendable () async throws -> ProcedureResult
    ) async -> TurnTrace {
        var trace = TurnTrace(user: user)
        trace.procedure = procedure
        return await record(trace, timeout: timeout) { trace, _ in
            trace.answer = try await run().summary
        }
    }

    /// Fills the trace under a watchdog. An error, or the timeout, ends up in the trace instead of
    /// being thrown, so the turn is graded as failed and the run goes on.
    private static func record(
        _ initial: TurnTrace, timeout: Double, fill: @escaping @Sendable (inout TurnTrace, Date) async throws -> Void
    ) async -> TurnTrace {
        let start = Date()
        let recording = Task { () -> TurnTrace in
            var trace = initial
            do {
                try await fill(&trace, start)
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
