import AgentCore
import AgentFiles
import FileTools
import Foundation
import Testing
import ToolKit

@testable import Agents

/// A procedure runs its steps in order with the model standing in: the runner collects and writes
/// the files itself and asks the model one bounded piece at a time.
struct ProcedureRunnerTests {
    /// Five kinds of step in order (子に頼む and 確かめる are in the test below): two reports in,
    /// one summary file out, the events the screen shows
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
            askAgent: Self.noChild, workspace: { workspace }, procedures: { [Self.monthlyReport] })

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
    /// A run that read no files (it started with 子に頼む) says nothing about files it did not read.
    @Test func theSummaryLeavesOutFilesWhenNoneWereRead() {
        #expect(ProcedureRunner.summary(files: 0, written: "報告.md", steps: 4, seconds: 9) == "報告.md を書きました（4 段、9.0 秒）")
        #expect(ProcedureRunner.summary(files: 0, written: nil, steps: 2, seconds: 3) == "終わりました（2 段、3.0 秒）")
    }

    @Test func aFailedCheckAnExistingOutputAndAnUnknownNameThrow() async throws {
        let test = try TestWorkspace()
        defer { test.remove() }
        try test.write("reports/売上-08.md", "8月の売上は100万円")
        let workspace = test.workspace
        let runner = ProcedureRunner(
            ask: { _ in "売上だけ" }, askAgent: Self.noChild, workspace: { workspace }, procedures: { [Self.monthlyReport] })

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

    /// 子に頼む hands the text so far to the child with the request and takes its report as the text
    /// (what it does shows as progress); 確かめる asks the model whether the written file meets the
    /// requirement and stops the run with its reason when it says no.
    @Test func asksAChildAndHasTheModelVerifyTheResult() async throws {
        let test = try TestWorkspace()
        defer { test.remove() }
        try test.write("notes/a.md", "配送業者は北陸物流")
        let asked = MessageLog()
        let workspace = test.workspace
        func runner(verdict: String) -> ProcedureRunner {
            ProcedureRunner(
                ask: { message in
                    asked.add(message)
                    return message.hasPrefix("次の文書が要件を満たすか") ? verdict : "まとめ: 北陸物流に決定"
                },
                askAgent: { name, task, _, progress in
                    asked.add("\(name): \(task)")
                    progress("ページを開く http://example.test/")
                    return "## 結論\n北陸物流は 2026 年に社名変更"
                },
                workspace: { workspace }, procedures: { [Self.research] })
        }

        var events: [String] = []
        for try await event in runner(verdict: "**はい**").run("research", inputs: [:]) { events.append(Self.line(event)) }

        #expect(
            events == [
                "start 0 notes/*.md", "progress 0 1 件", "finish 0",
                "start 1 @web 各社の最新情報を調べる", "progress 1 @web · ページを開く http://example.test/", "finish 1",
                "start 2 一つにまとめる", "finish 2",
                "start 3 調査.md", "finish 3",
                "start 4 社名が最新", "finish 4",
                "done 調査.md",
            ])
        #expect(asked.all[0] == "web: 各社の最新情報を調べる\n\n## a.md\n配送業者は北陸物流")
        #expect(asked.all[1] == "一つにまとめる\n\n## 結論\n北陸物流は 2026 年に社名変更")
        #expect(asked.all[2].hasPrefix("次の文書が要件を満たすか確かめて。"))
        #expect(asked.all[2].hasSuffix("要件: 社名が最新\n\n文書:\nまとめ: 北陸物流に決定"))

        try FileManager.default.removeItem(at: test.work.appending(path: "調査.md"))
        await #expect(throws: ProcedureError.verifyFailed(reason: "いいえ、社名が古いままです")) {
            for try await _ in runner(verdict: "いいえ、社名が古いままです").run("research", inputs: [:]) {}
        }
    }

    /// A run has the model from its first step to its end (ModelQueue): other work that comes
    /// meanwhile waits for the whole run, and the run's child and asks, turns of their own that
    /// take the model too, run inside it without waiting (waiting there would never end).
    @Test(.timeLimit(.minutes(1))) func aRunHasTheModelForAllItsAsks() async throws {
        let test = try TestWorkspace()
        defer { test.remove() }
        let queue = ModelQueue()
        let order = MessageLog()
        let (otherIsInLine, signal) = AsyncStream<Void>.makeStream()
        let workspace = test.workspace
        let runner = ProcedureRunner(
            ask: { _ in try await queue.run { order.add("ask"); return "まとめ" } },
            askAgent: { _, _, _, _ in
                for await _ in otherIsInLine { break }
                return try await queue.run { order.add("child"); return "## 結論\n北陸物流" }
            },
            queue: queue, workspace: { workspace }, procedures: { [Self.childThenCombine] })

        var other: Task<Void, Error>?
        for try await event in runner.run("child-then-combine", inputs: [:]) {
            guard case .stepStarted(0, _) = event else { continue }
            other = Task {
                try await queue.run(waiting: { signal.yield() }) {
                    order.add("other")
                    signal.yield()
                }
            }
        }
        try await other?.value

        #expect(order.all == ["child", "ask", "other"])
    }

    static let childThenCombine = ProcedureDefinition(
        name: "child-then-combine", description: "子に調べさせてまとめる", inputs: [],
        steps: [.askAgent(name: "web", request: "各社の最新情報を調べる"), .combine(request: "一つにまとめる")],
        file: URL(fileURLWithPath: "/definitions/Procedures/child-then-combine.md"))

    static let research = ProcedureDefinition(
        name: "research", description: "メモの内容を子に調べさせて確かめる", inputs: [],
        steps: [
            .collect(pattern: "notes/*.md"), .askAgent(name: "web", request: "各社の最新情報を調べる"), .combine(request: "一つにまとめる"),
            .write(path: "調査.md"), .verify(requirement: "社名が最新"),
        ],
        file: URL(fileURLWithPath: "/definitions/Procedures/research.md"))

    /// Stands in for the children when a procedure has no 子に頼む step.
    static let noChild: ProcedureRunner.AskAgent = { name, _, _, _ in throw ProcedureError.unknownAgent(name) }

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
