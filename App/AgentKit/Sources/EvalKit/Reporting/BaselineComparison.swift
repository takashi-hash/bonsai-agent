import Foundation

/// Finds what got worse than the accepted baseline, and what the baseline cannot tell.
public enum BaselineComparison {
    /// One line per scenario whose pass rate dropped or whose median time grew by more than half
    /// (plus 2 s, so short scenarios do not trip on noise). Empty means no regression among the
    /// scenarios the baseline has (`notInBaseline` lists the others).
    public static func regressions(_ summary: RunSummary, baseline: RunSummary) -> [String] {
        let old = Dictionary(uniqueKeysWithValues: baseline.scenarios.map { ($0.id, $0) })
        var lines: [String] = []
        for scenario in summary.scenarios {
            guard let before = old[scenario.id] else { continue }
            if scenario.passRate < before.passRate {
                lines.append(
                    "\(scenario.id): 合格率 \(MarkdownReport.percent(before.passRate)) → \(MarkdownReport.percent(scenario.passRate))")
            }
            if before.medianSeconds > 0, scenario.medianSeconds > before.medianSeconds * 1.5 + 2 {
                lines.append(
                    String(format: "%@: 時間 %.1f秒 → %.1f秒", scenario.id, before.medianSeconds, scenario.medianSeconds))
            }
        }
        return lines
    }

    /// The ids of the run's scenarios that the baseline does not have: nothing to compare them
    /// with, so a regression there goes unseen until the baseline is renewed.
    public static func notInBaseline(_ summary: RunSummary, baseline: RunSummary) -> [String] {
        let known = Set(baseline.scenarios.map(\.id))
        return summary.scenarios.map(\.id).filter { !known.contains($0) }
    }
}
