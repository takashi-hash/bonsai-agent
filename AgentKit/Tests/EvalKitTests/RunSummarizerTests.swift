import Foundation
import Testing

@testable import EvalKit

struct RunSummarizerTests {
    @Test func countsPassesOverallAndPerScenario() {
        let results = [
            Samples.result("a", passed: true, seconds: 10, trial: 1),
            Samples.result("a", passed: false, seconds: 20, trial: 2),
            Samples.result("b", passed: true, seconds: 5),
        ]
        let summary = RunSummarizer.summarize(results, runID: "r", startedAt: Date(), setup: ["model": "m"])
        #expect(summary.cases == 3)
        #expect(summary.passedCases == 2)
        #expect(summary.advisoryPassRate == 1)
        #expect(summary.scenarios.map(\.id) == ["a", "b"])
        #expect(summary.scenarios[0].passRate == 0.5)
        #expect(summary.scenarios[0].trials == 2)
        #expect(summary.setup["model"] == "m")
    }
}
