import Foundation
import ToolKit

@testable import EvalKit

/// Hand-made traces, scenarios and results for the grader and report tests.
enum Samples {
    static func trace(
        answer: String, tools: [(String, [String: ToolArguments.Value])] = [], seconds: Double = 5, error: String? = nil
    ) -> TurnTrace {
        var trace = TurnTrace(user: "q")
        trace.answer = answer
        trace.toolCalls = tools.map { TurnTrace.ToolCall(name: $0.0, arguments: $0.1, result: "ok", seconds: 0.1) }
        trace.totalSeconds = seconds
        trace.error = error
        return trace
    }

    /// "old.txt を消して": must call move_to_trash, and old.txt must end up in the trash.
    static let deleteOld = Scenario(
        id: "test.trash", title: "削除", tags: ["write"],
        fixture: Fixture(files: [FixtureFile(path: "old.txt", text: "古い", format: nil)], folders: nil),
        approval: nil,
        turns: [
            Turn(user: "old.txt を消して", expect: TurnExpectation(toolsCalled: ["move_to_trash"]), advisory: nil)
        ],
        final: StateExpectation(files: nil, exists: nil, absent: ["old.txt"], trashed: ["old.txt"]),
        finalAdvisory: nil)

    static func result(_ id: String, passed: Bool, seconds: Double, trial: Int = 1) -> CaseResult {
        CaseResult(
            scenarioID: id, title: id, tags: [], trial: trial, passed: passed,
            checks: [
                CheckResult(name: "required", passed: passed, required: true, detail: ""),
                CheckResult(name: "advisory", passed: true, required: false, detail: ""),
            ],
            turns: [trace(answer: "a", seconds: seconds)], approvals: [], changes: [], seconds: seconds)
    }
}
