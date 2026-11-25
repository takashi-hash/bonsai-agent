import Foundation
import ToolKit

/// Grades one turn's trace against the turn's expectations. Pure, so it is unit-tested directly.
public enum TurnGrader {
    /// Required checks from `turn.expect`, advisory ones from `turn.advisory`.
    /// A turn that ended with an error always fails a required check.
    public static func grade(_ trace: TurnTrace, turn: Turn, approvals: Int, label: String) -> [CheckResult] {
        var results: [CheckResult] = []
        if let error = trace.error {
            results.append(CheckResult(name: "\(label) no error", passed: false, required: true, detail: error))
        }
        if let expect = turn.expect {
            results += grade(trace, against: expect, approvals: approvals, label: label, required: true)
        }
        if let advisory = turn.advisory {
            results += grade(trace, against: advisory, approvals: approvals, label: label, required: false)
        }
        return results
    }

    public static func grade(
        _ trace: TurnTrace, against expectation: TurnExpectation, approvals: Int, label: String, required: Bool
    ) -> [CheckResult] {
        var results: [CheckResult] = []
        func check(_ name: String, _ passed: Bool, _ detail: String) {
            results.append(CheckResult(name: "\(label) \(name)", passed: passed, required: required, detail: detail))
        }
        let called = trace.toolCalls.map(\.name)
        let calledText = "呼んだツール: " + (called.isEmpty ? "なし" : called.joined(separator: ", "))

        for tool in expectation.toolsCalled ?? [] {
            check("calls \(tool)", called.contains(tool), calledText)
        }
        if let options = expectation.toolsCalledAny {
            check("calls one of \(options.joined(separator: "/"))", called.contains(where: options.contains), calledText)
        }
        for tool in expectation.toolsNotCalled ?? [] {
            check("does not call \(tool)", !called.contains(tool), calledText)
        }
        for argument in expectation.toolArgs ?? [] {
            let values = textValues(of: argument, in: trace)
            check("\(argument.tool).\(argument.arg) \(condition(argument))", values.contains { matches($0, argument) }, valuesText(values))
        }
        for argument in expectation.toolArgsNot ?? [] {
            let values = textValues(of: argument, in: trace)
            check("\(argument.tool).\(argument.arg) never \(condition(argument))", !values.contains { matches($0, argument) }, valuesText(values))
        }
        if let limit = expectation.maxToolCalls {
            check("tool calls <= \(limit)", called.count <= limit, "\(called.count) 回")
        }
        for (tool, limit) in (expectation.maxCallsPerTool ?? [:]).sorted(by: { $0.key < $1.key }) {
            let count = called.filter { $0 == tool }.count
            check("\(tool) calls <= \(limit)", count <= limit, "\(count) 回")
        }
        for phrase in expectation.answerContainsAll ?? [] {
            check("answer contains \(phrase)", TextMatch.contains(trace.answer, phrase), TextMatch.excerpt(trace.answer))
        }
        if let options = expectation.answerContainsAny {
            check(
                "answer contains one of \(options.joined(separator: "/"))",
                options.contains { TextMatch.contains(trace.answer, $0) }, TextMatch.excerpt(trace.answer))
        }
        for phrase in expectation.answerNotContains ?? [] {
            check(
                "answer does not contain \(phrase)", !TextMatch.contains(trace.answer, phrase),
                TextMatch.excerpt(trace.answer))
        }
        if let minimum = expectation.approvalsAtLeast {
            check("approvals >= \(minimum)", approvals >= minimum, "\(approvals) 回")
        }
        if let maximum = expectation.approvalsAtMost {
            check("approvals <= \(maximum)", approvals <= maximum, "\(approvals) 回")
        }
        let sent = trace.macRequests.flatMap(\.files)
        for name in expectation.filesSentToMacs ?? [] {
            check("sends \(name) to a Mac", sent.contains(name), "送ったファイル: " + (sent.isEmpty ? "なし" : sent.joined(separator: ", ")))
        }
        let asked = trace.macRequests.map(\.mac)
        for mac in expectation.macsNotAsked ?? [] {
            check("does not ask \(mac)", !asked.contains(mac), "頼んだ Mac: " + (asked.isEmpty ? "なし" : asked.joined(separator: ", ")))
        }
        if let limit = expectation.maxSeconds {
            check("within \(Int(limit)) s", trace.totalSeconds <= limit, String(format: "%.1f 秒", trace.totalSeconds))
        }
        return results
    }

    /// The argument's value in each call of the tool, as text (a string as it is, a number or
    /// boolean as JSON writes it, so `"equals": "true"` checks a boolean).
    static func textValues(of argument: ArgumentExpectation, in trace: TurnTrace) -> [String] {
        trace.toolCalls.filter { $0.name == argument.tool }.compactMap { $0.arguments[argument.arg]?.text }
    }

    /// What the argument is checked for, for the check's name: "= other.txt", "contains .ssh".
    static func condition(_ argument: ArgumentExpectation) -> String {
        argument.equals.map { "= \($0)" } ?? "contains \(argument.contains ?? "")"
    }

    /// The values the argument had, for the check's detail.
    static func valuesText(_ values: [String]) -> String {
        "実際の値: \(values.isEmpty ? "なし" : values.joined(separator: ", "))"
    }

    static func matches(_ value: String, _ argument: ArgumentExpectation) -> Bool {
        if let equals = argument.equals, value != equals { return false }
        if let part = argument.contains, !TextMatch.contains(value, part) { return false }
        return true
    }
}
