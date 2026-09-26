import Foundation

/// Writes a run's files: summary.json, results.json (every check), traces.jsonl (one turn per line)
/// and report.md.
public enum ReportWriter {
    public static func write(_ results: [CaseResult], summary: RunSummary, to folder: URL) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let pretty = JSONEncoder()
        pretty.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        try pretty.encode(summary).write(to: folder.appending(path: "summary.json"))
        try pretty.encode(results).write(to: folder.appending(path: "results.json"))
        try traceLines(results).write(to: folder.appending(path: "traces.jsonl"), atomically: true, encoding: .utf8)
        try MarkdownReport.render(results, summary: summary)
            .write(to: folder.appending(path: "report.md"), atomically: true, encoding: .utf8)
    }

    static func traceLines(_ results: [CaseResult]) throws -> String {
        struct Line: Encodable {
            let scenario: String
            let trial: Int
            let turn: Int
            let trace: TurnTrace
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        var lines: [String] = []
        for result in results {
            for (index, turn) in result.turns.enumerated() {
                let data = try encoder.encode(
                    Line(scenario: result.scenarioID, trial: result.trial, turn: index + 1, trace: turn))
                lines.append(String(decoding: data, as: UTF8.self))
            }
        }
        return lines.joined(separator: "\n") + "\n"
    }
}
