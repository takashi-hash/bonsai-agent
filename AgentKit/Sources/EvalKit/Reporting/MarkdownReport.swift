import Foundation

/// The human-readable report.md: the numbers, one row per case with why it failed, and the setup.
enum MarkdownReport {
    static func render(_ results: [CaseResult], summary: RunSummary) -> String {
        var text = """
            # エージェント評価 \(summary.runID)

            | 項目 | 値 |
            |---|---|
            | 合格 | \(summary.passedCases) / \(summary.cases)（\(percent(summary.passRate))） |
            | 助言チェックの達成率 | \(percent(summary.advisoryPassRate)) |
            | 1ターンの時間（中央値 / 90%） | \(String(format: "%.1f 秒 / %.1f 秒", summary.turnSecondsMedian, summary.turnSecondsP90)) |
            | 最初の文字が出るまで（中央値） | \(String(format: "%.1f 秒", summary.firstTextSecondsMedian)) |
            | 1ターンで新しく読んだトークン（平均） | \(String(format: "%.0f", summary.newPromptTokensPerTurn)) |
            | 1ターンで書いたトークン（平均） | \(String(format: "%.0f", summary.generatedTokensPerTurn)) |
            | 1ターンのツール呼び出し（平均） | \(String(format: "%.1f", summary.toolCallsPerTurn)) |

            ## シナリオ

            | シナリオ | 合格 | 時間 | 落ちたチェック |
            |---|---|---|---|

            """
        for result in results {
            text += row(result)
        }
        text += "\n## 実行条件\n\n"
        for key in summary.setup.keys.sorted() {
            text += "- \(key): \(summary.setup[key] ?? "")\n"
        }
        return text
    }

    static func row(_ result: CaseResult) -> String {
        let failed = result.checks.filter { !$0.passed }.map { check in
            "\(check.required ? "" : "（助言）")\(check.name): \(check.detail)".replacingOccurrences(of: "|", with: "/")
        }
        return "| \(result.scenarioID) #\(result.trial) | \(result.passed ? "○" : "×") | "
            + String(format: "%.1f 秒", result.seconds) + " | \(failed.joined(separator: "<br>")) |\n"
    }

    static func percent(_ value: Double) -> String {
        String(format: "%.0f%%", value * 100)
    }
}
