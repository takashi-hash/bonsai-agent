import AgentCore

/// Plays back fixed procedure events instead of carrying a procedure out; with a `failure`, the run
/// fails with it after the events (as one whose 検査する did not pass does).
struct ScriptedProcedures: ProcedureRunning {
    var events: [ProcedureEvent] = []
    var failure: AgentError?

    func run(_ name: String, inputs: [String: String]) -> AsyncThrowingStream<ProcedureEvent, Error> {
        AsyncThrowingStream { continuation in
            for event in events { continuation.yield(event) }
            continuation.finish(throwing: failure)
        }
    }
}
