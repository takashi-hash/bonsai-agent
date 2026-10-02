/// The numbers of one evaluation run, and what it ran with. Saved as summary.json; the accepted
/// one is kept as Evals/baseline.json and every new run is compared with it.
public struct RunSummary: Codable, Sendable {
    public struct ScenarioSummary: Codable, Sendable {
        public let id: String
        public let title: String
        public let trials: Int
        public let passed: Int
        public let passRate: Double
        public let advisoryPassRate: Double
        public let medianSeconds: Double
    }

    public let runID: String
    public let startedAt: String
    /// What was measured: model, sampling, instructions, the agents with their tools and how many
    /// tokens each starts with, machine.
    public let setup: [String: String]
    public let cases: Int
    public let passedCases: Int
    public let passRate: Double
    public let advisoryPassRate: Double
    public let turnSecondsMedian: Double
    public let turnSecondsP90: Double
    public let firstTextSecondsMedian: Double
    public let newPromptTokensPerTurn: Double
    public let generatedTokensPerTurn: Double
    public let toolCallsPerTurn: Double
    public let scenarios: [ScenarioSummary]
}
