import AgentCore
import AgentFiles
import Foundation
import Testing
import ToolKit

@testable import Agents

/// A procedure runs its steps in order with the model standing in: the runner collects and writes
/// the files itself and asks the model one bounded piece at a time.
struct ProcedureRunnerTests {
    /// Every kind of step once: two reports in, one summary file out, the events the screen shows
    /// (each step with its argument filled in), and the file recorded under the caller's call id,
    /// which is how the app's card comes to offer 元に戻す.
    @Test func runsEveryKindOfStepInOrderAndReportsWhatItWrote() async throws {
        let test = try TestWorkspace()
        defer { test.remove() }
        try test.write("reports/売上-09.md", "9月の売上は120万円")
        try test.write("reports/売上-08.md", "8月の売上は100万円")
        let asked = MessageLog()
        let report = "# 月次報告\n## 売上\n220万円\n## 課題\nなし"
        let workspace = test.workspace
        let runner = ProcedureRunner(
            ask: { message in
                asked.add(message)
                return message.hasPrefix("次の文書「") ? "要約: " + message.split(separator: "「")[1].split(separator: "」")[0] : report
            },
            workspace: { workspace }, procedures: { [Self.monthlyReport] })

        var events: [String] = []
        var result: ProcedureResult?
        let id = UUID()
        try await ToolCallContext.$callID.withValue(id) {
            for try await event in runner.run("monthly-report", inputs: ["folder": "reports"]) {
                events.append(Self.line(event))
                if case .finished(let finished) = event { result = finished }
            }
        }

        let output = "月次報告-\(Self.thisMonth).md"
        #expect(
            events == [
                "start 0 reports/*.md", "progress 0 2 件", "finish 0",
                "start 1 売上を 1 行で", "progress 1 1 / 2 · 売上-08.md", "progress 1 2 / 2 · 売上-09.md", "finish 1",
                "start 2 月次報告の形に。数字はそのまま", "finish 2",
                "start 3 \(output)", "finish 3",
                "start 4 「売上」、「課題」", "finish 4",
                "done \(output)",
            ])
        #expect(
            asked.all == [
                "次の文書「売上-08.md」について答えて。\n\n8月の売上は100万円\n\n売上を 1 行で",
                "次の文書「売上-09.md」について答えて。\n\n9月の売上は120万円\n\n売上を 1 行で",
                "月次報告の形に。数字はそのまま\n\n## 売上-08.md\n要約: 売上-08.md\n\n## 売上-09.md\n要約: 売上-09.md",
            ])
        #expect(try test.read(output) == report)
        #expect(result?.outputs == [output])
        #expect(result?.summary.hasPrefix("2 件を読み、\(output) を書きました（5 段、") == true)
        // Written like a tool's file under the caller's call, so the chat can take it back.
        #expect(await workspace.changes.canUndo(callID: id))
    }

    /// A check that fails names what is missing; the file it left makes the next run's write say
    /// what to do; a name no file has is refused before anything runs.
    @Test func aFailedCheckAnExistingOutputAndAnUnknownNameThrow() async throws {
        let test = try TestWorkspace()
        defer { test.remove() }
        try test.write("reports/売上-08.md", "8月の売上は100万円")
        let workspace = test.workspace
        let runner = ProcedureRunner(ask: { _ in "売上だけ" }, workspace: { workspace }, procedures: { [Self.monthlyReport] })

        await #expect(throws: ProcedureError.checkFailed(missing: ["課題"])) {
            for try await _ in runner.run("monthly-report", inputs: ["folder": "reports"]) {}
        }
        let output = "月次報告-\(Self.thisMonth).md"
        await #expect(
            throws: ProcedureError.stepFailed(title: "書き出す", message: "\(output) は既にあります。出力の名前を変えるか、ファイルをどけてください")
        ) {
            for try await _ in runner.run("monthly-report", inputs: ["folder": "reports"]) {}
        }
        await #expect(throws: ProcedureError.unknown("nobody")) {
            for try await _ in runner.run("nobody", inputs: [:]) {}
        }
    }

    static let monthlyReport = ProcedureDefinition(
        name: "monthly-report", description: "各ファイルを要約して報告書を作る",
        inputs: [ProcedureInput(key: "folder", defaultValue: "docs"), ProcedureInput(key: "output", defaultValue: "月次報告-{年月}.md")],
        steps: [
            .collect(pattern: "{folder}/*.md"), .askEachFile(request: "売上を 1 行で"), .combine(request: "月次報告の形に。数字はそのまま"),
            .write(path: "{output}"), .check(contains: ["売上", "課題"]),
        ],
        file: URL(fileURLWithPath: "/definitions/Procedures/monthly-report.md"))

    /// "yyyy-MM" today, counted independently of the runner.
    static var thisMonth: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = "yyyy-MM"
        return formatter.string(from: Date())
    }

    private static func line(_ event: ProcedureEvent) -> String {
        switch event {
        case .stepStarted(let index, let detail): "start \(index) \(detail)"
        case .progress(let index, let text): "progress \(index) \(text)"
        case .stepFinished(let index, _): "finish \(index)"
        case .finished(let result): "done \(result.outputs.joined(separator: ","))"
        }
    }
}
