import Foundation
import Testing

@testable import EvalKit

struct BaselineComparisonTests {
    static func summary(_ results: [CaseResult]) -> RunSummary {
        RunSummarizer.summarize(results, runID: "r", startedAt: Date(), setup: [:])
    }

    @Test func aDroppedPassRateIsARegression() {
        let baseline = Self.summary([Samples.result("a", passed: true, seconds: 10)])
        let current = Self.summary([Samples.result("a", passed: false, seconds: 10)])
        #expect(BaselineComparison.regressions(current, baseline: baseline).count == 1)
    }

    @Test func aMuchSlowerScenarioIsARegressionButNoiseIsNot() {
        let baseline = Self.summary([Samples.result("a", passed: true, seconds: 10)])
        #expect(BaselineComparison.regressions(Self.summary([Samples.result("a", passed: true, seconds: 30)]), baseline: baseline).count == 1)
        #expect(BaselineComparison.regressions(Self.summary([Samples.result("a", passed: true, seconds: 16)]), baseline: baseline).isEmpty)
    }

    @Test func newScenariosAreNotRegressions() {
        let baseline = Self.summary([Samples.result("a", passed: true, seconds: 10)])
        let current = Self.summary([Samples.result("new", passed: false, seconds: 10)])
        #expect(BaselineComparison.regressions(current, baseline: baseline).isEmpty)
    }
}
