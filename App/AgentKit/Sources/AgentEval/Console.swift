import Darwin
import EvalKit
import Foundation

/// Everything AgentEval prints.
enum Console {
    static func fail(_ message: String) -> Never {
        print("ERROR: \(message)")
        exit(2)
    }

    static func modelLoaded(seconds: Double, scenarios: Int, trials: Int) {
        print(String(format: "model loaded in %.1f s — %d scenarios × %d trials", seconds, scenarios, trials))
    }

    static func startTokens(_ starts: [StartTokens]) {
        print("会話の始まり（トークン）: " + starts.map { "\($0.name) \($0.tokens) / \($0.limit)" }.joined(separator: "、"))
        for start in starts where start.tokens > start.limit {
            print("  ⚠︎ \(start.name) が上限を超えています。指示文を短くするか、ツールを減らしてください")
        }
    }

    static func caseFinished(_ result: CaseResult, index: Int, total: Int) {
        print(
            String(
                format: "[%d/%d] %@ #%d %@ (%.1f s)", index, total, result.scenarioID, result.trial,
                result.passed ? "PASS" : "FAIL", result.seconds))
        for check in result.checks where !check.passed {
            print("      \(check.required ? "✗" : "△") \(check.name) — \(check.detail)")
        }
    }

    static func summary(_ summary: RunSummary, folder: URL) {
        print(
            String(
                format: "\n合格 %d / %d（%.0f%%）  助言チェック %.0f%%  1ターン中央値 %.1f 秒", summary.passedCases,
                summary.cases, summary.passRate * 100, summary.advisoryPassRate * 100, summary.turnSecondsMedian))
        print("結果: \(folder.path)/report.md")
    }

    /// - notInBaseline: the scenarios the baseline does not have, which were not compared.
    static func comparison(_ regressions: [String], notInBaseline: [String], baselineID: String) {
        if regressions.isEmpty {
            print("基準（\(baselineID)）からの悪化: なし")
        } else {
            print("基準（\(baselineID)）から悪化:\n" + regressions.map { "  - " + $0 }.joined(separator: "\n"))
        }
        if !notInBaseline.isEmpty {
            print("基準にないので比べていないお題（\(notInBaseline.count)）: " + notInBaseline.joined(separator: ", "))
        }
    }

    static func noBaseline() {
        print("基準がまだありません。この結果を基準にするなら --write-baseline を付けて実行してください")
    }

    static func baselineSaved(_ url: URL) {
        print("基準を更新しました: \(url.path)")
    }
}
