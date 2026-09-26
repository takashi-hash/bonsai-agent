/// What a procedure run produced: a line or two for the person (and for the model's next message),
/// and the files it wrote as the model reads their paths.
public struct ProcedureResult: Sendable, Equatable, Codable {
    public let summary: String
    public let outputs: [String]
    public let seconds: Double

    public init(summary: String, outputs: [String], seconds: Double) {
        self.summary = summary
        self.outputs = outputs
        self.seconds = seconds
    }
}
