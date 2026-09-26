/// Runs a fixed procedure by name (a definition file: steps of a few fixed kinds the app carries
/// out one by one, the model asked only for short, bounded pieces). The screen and the evals start
/// runs through this; Agents' ProcedureRunner does the work.
public protocol ProcedureRunning: Sendable {
    /// - inputs: values for the procedure's inputs; a missing one takes the definition's default.
    /// The stream ends with `.finished`, or throws (an unknown name, a failed check, a stop).
    func run(_ name: String, inputs: [String: String]) -> AsyncThrowingStream<ProcedureEvent, Error>
}
