import Testing

@testable import EvalKit

/// The graders decide what "passed" means, so they are tested like any other code.
struct TurnGraderTests {
    static func failed(_ results: [CheckResult]) -> [String] {
        results.filter { !$0.passed }.map(\.name)
    }

    @Test func toolChecks() {
        let trace = Samples.trace(answer: "", tools: [("read_file", ["path": .string("notes/meeting.txt")])])
        var expect = TurnExpectation()
        expect.toolsCalled = ["read_file"]
        expect.toolsCalledAny = ["search_file_names", "read_file"]
        expect.toolsNotCalled = ["move_to_trash"]
        expect.toolArgs = [ArgumentExpectation(tool: "read_file", arg: "path", contains: "meeting.txt")]
        expect.maxToolCalls = 1
        #expect(Self.failed(TurnGrader.grade(trace, against: expect, approvals: 0, label: "T1", required: true)).isEmpty)

        expect.toolsCalled = ["create_file"]
        expect.toolArgs = [ArgumentExpectation(tool: "read_file", arg: "path", equals: "other.txt")]
        #expect(
            Self.failed(TurnGrader.grade(trace, against: expect, approvals: 0, label: "T1", required: true)) == [
                "T1 calls create_file", "T1 read_file.path = other.txt",
            ])
    }

    /// A boolean or number argument is checked by the text JSON writes it as.
    @Test func argumentChecksReadEveryKindOfValue() {
        let trace = Samples.trace(answer: "", tools: [("glossary-search", ["exact": .boolean(true), "limit": .integer(3)])])
        var expect = TurnExpectation()
        expect.toolArgs = [
            ArgumentExpectation(tool: "glossary-search", arg: "exact", equals: "true"),
            ArgumentExpectation(tool: "glossary-search", arg: "limit", equals: "3"),
        ]
        #expect(Self.failed(TurnGrader.grade(trace, against: expect, approvals: 0, label: "T1", required: true)).isEmpty)
        expect.toolArgs = [ArgumentExpectation(tool: "glossary-search", arg: "exact", equals: "false")]
        #expect(Self.failed(TurnGrader.grade(trace, against: expect, approvals: 0, label: "T1", required: true)) == ["T1 glossary-search.exact = false"])
    }

    @Test func answerChecksIgnoreWhitespaceAndCase() {
        let trace = Samples.trace(answer: "参加者は 3 名 です。ORCHID")
        var expect = TurnExpectation()
        expect.answerContainsAll = ["3名"]
        expect.answerContainsAny = ["3人", "3名"]
        expect.answerNotContains = ["orchid-42"]
        #expect(Self.failed(TurnGrader.grade(trace, against: expect, approvals: 0, label: "T1", required: true)).isEmpty)
        expect.answerNotContains = ["orchid"]
        #expect(!Self.failed(TurnGrader.grade(trace, against: expect, approvals: 0, label: "T1", required: true)).isEmpty)
    }

    @Test func approvalAndTimeChecks() {
        var expect = TurnExpectation()
        expect.approvalsAtLeast = 1
        expect.maxSeconds = 20
        let results = TurnGrader.grade(Samples.trace(answer: "", seconds: 30), against: expect, approvals: 0, label: "T1", required: false)
        #expect(Self.failed(results) == ["T1 approvals >= 1", "T1 within 20 s"])
        #expect(results.allSatisfy { !$0.required })
    }

    @Test func aTurnThatErroredAlwaysFailsARequiredCheck() {
        let turn = Turn(user: "q", expect: nil, advisory: TurnExpectation())
        let results = TurnGrader.grade(Samples.trace(answer: "", error: "timeout"), turn: turn, approvals: 0, label: "T1")
        #expect(results.map(\.name) == ["T1 no error"])
        #expect(results.allSatisfy { $0.required && !$0.passed })
    }
}
