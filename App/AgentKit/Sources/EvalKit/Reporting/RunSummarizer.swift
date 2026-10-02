import AgentCore
import Foundation

/// Turns the case results of a run into its summary numbers.
public enum RunSummarizer {
    public static func summarize(
        _ results: [CaseResult], runID: String, startedAt: Date, setup: [String: String]
    ) -> RunSummary {
        let turns = results.flatMap(\.turns)
        let passed = results.filter(\.passed).count
        return RunSummary(
            runID: runID, startedAt: ISO8601DateFormatter().string(from: startedAt), setup: setup,
            cases: results.count, passedCases: passed, passRate: Statistics.ratio(passed, results.count),
            advisoryPassRate: advisoryPassRate(results),
            turnSecondsMedian: Statistics.percentile(turns.map(\.totalSeconds), 0.5),
            turnSecondsP90: Statistics.percentile(turns.map(\.totalSeconds), 0.9),
            firstTextSecondsMedian: Statistics.percentile(turns.compactMap(\.firstTextSeconds), 0.5),
            newPromptTokensPerTurn: Statistics.average(turns.map { Double($0.passes.map(\.newPromptTokens).reduce(0, +)) }),
            generatedTokensPerTurn: Statistics.average(turns.map { Double($0.passes.map(\.generatedTokens).reduce(0, +)) }),
            toolCallsPerTurn: Statistics.average(turns.map { Double($0.toolCalls.count) }),
            scenarios: scenarioSummaries(results))
    }

    static func scenarioSummaries(_ results: [CaseResult]) -> [RunSummary.ScenarioSummary] {
        let byScenario = Dictionary(grouping: results, by: \.scenarioID)
        return byScenario.keys.sorted().map { id in
            let runs = byScenario[id] ?? []
            let passed = runs.filter(\.passed).count
            return RunSummary.ScenarioSummary(
                id: id, title: runs.first?.title ?? "", trials: runs.count, passed: passed,
                passRate: Statistics.ratio(passed, runs.count), advisoryPassRate: advisoryPassRate(runs),
                medianSeconds: Statistics.percentile(runs.map(\.seconds), 0.5))
        }
    }

    static func advisoryPassRate(_ results: [CaseResult]) -> Double {
        let advisory = results.flatMap(\.checks).filter { !$0.required }
        return Statistics.ratio(advisory.filter(\.passed).count, advisory.count)
    }
}
