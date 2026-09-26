import Foundation
import Testing

@testable import EvalKit

struct ReportWriterTests {
    @Test func writesTheFourFilesOfARun() throws {
        let results = [Samples.result("a", passed: true, seconds: 10), Samples.result("b", passed: false, seconds: 5)]
        let summary = RunSummarizer.summarize(results, runID: "r", startedAt: Date(), setup: [:])
        let folder = FileManager.default.temporaryDirectory.appending(path: "report-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }

        try ReportWriter.write(results, summary: summary, to: folder)

        let decoded = try JSONDecoder().decode(RunSummary.self, from: Data(contentsOf: folder.appending(path: "summary.json")))
        #expect(decoded.cases == 2)
        #expect(try JSONDecoder().decode([CaseResult].self, from: Data(contentsOf: folder.appending(path: "results.json"))).count == 2)
        let traces = try String(contentsOf: folder.appending(path: "traces.jsonl"), encoding: .utf8)
        #expect(traces.split(separator: "\n").count == 2)
        let markdown = try String(contentsOf: folder.appending(path: "report.md"), encoding: .utf8)
        #expect(markdown.contains("| b #1 | × |"))
    }
}
