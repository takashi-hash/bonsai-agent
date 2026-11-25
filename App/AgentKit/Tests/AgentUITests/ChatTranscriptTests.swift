import AgentCore
import Foundation
import Testing
import ToolKit

@testable import AgentUI

/// How events become the messages on screen.
struct ChatTranscriptTests {
    @Test func aToolCallAndAStreamedAnswerBecomeTwoMessages() {
        var transcript = ChatTranscript()
        transcript.addUserMessage("memo.txt を作って")
        for event in SampleEvents.answerWithTool { transcript.apply(event) }

        #expect(transcript.messages.map(\.kind) == [.user, .tool(running: false), .assistant])
        #expect(transcript.messages[1].text == "ファイルを作る")
        #expect(transcript.messages[1].detail == "memo.txt → 作成しました: memo.txt（8文字）")
        #expect(transcript.messages[2].text == "memo.txt を作成しました。")
        #expect(transcript.messages[2].detail == "4.2 秒")
    }

    @Test func aRunningToolShowsItsArgument() {
        var transcript = ChatTranscript()
        transcript.apply(.toolStarted(SampleEvents.createCall))
        #expect(transcript.messages.map(\.kind) == [.tool(running: true)])
        #expect(transcript.messages[0].detail == "memo.txt")
    }

    @Test func whitespaceAloneDoesNotOpenABubble() {
        var transcript = ChatTranscript()
        transcript.apply(.text("\n  "))
        #expect(transcript.messages.isEmpty)
    }

    @Test func noticesAreSeparateMessages() {
        var transcript = ChatTranscript()
        transcript.addNotice("エラー: 例", isError: true)
        #expect(transcript.messages.map(\.kind) == [.notice(isError: true)])
    }

    /// A child agent's tool calls come inside the call that asked it; its answer is that call's result.
    @Test func aChildsToolCallsAreShownIndentedUnderTheCallThatAskedIt() {
        let ask = ToolInvocation(name: "ask_agent", displayName: "エージェントに頼む", arguments: ["agent": .string("web")])
        let step = ToolInvocation(name: "open_page", displayName: "ページを開く", arguments: [:])
        var transcript = ChatTranscript()
        let events: [AgentEvent] = [
            .toolStarted(ask),
            .inside(ask, .toolStarted(step)),
            .inside(ask, .toolFinished(step, result: "本文", seconds: 0.1)),
            .inside(ask, .text("晴れ")),
            .toolFinished(ask, result: "［web からの報告］", seconds: 3),
        ]
        for event in events { transcript.apply(event) }

        #expect(transcript.messages.map(\.kind) == [.tool(running: false), .tool(running: false)])
        #expect(transcript.messages.map(\.isNested) == [false, true])
    }

    /// A request the agent sent another Mac shows as its card, under the session's id, in place of
    /// the call that sent it: the card follows the request, so the call's row would say it twice.
    @Test func aRequestTheAgentSentShowsAsItsCardInPlaceOfTheCall() {
        let ask = ToolInvocation(name: "ask_agent", displayName: "エージェントに頼む", arguments: ["agent": .string("mac:Studio")])
        let session = UUID()
        var transcript = ChatTranscript()
        let events: [AgentEvent] = [
            .toolStarted(ask),
            .inside(ask, .askedMac(id: session, name: "Studio", task: "売上表の要点")),
            .inside(ask, .waitingForModel),
            .toolFinished(ask, result: "［mac:Studio からの返事］", seconds: 30),
            .text("要点は 3 つです"),
        ]
        for event in events { transcript.apply(event) }

        #expect(transcript.messages.map(\.kind) == [.asked(to: "Studio"), .assistant])
        #expect(transcript.messages[0].id == session && transcript.messages[0].text == "売上表の要点")
    }

    /// A procedure's card follows its run: the step that runs (its argument filled in as it starts)
    /// and its notes, the time each step took, and the result; a failure marks the step that was
    /// running. Events reach the last card.
    @Test func aProcedureRunBecomesOneCardThatFollowsItsSteps() {
        var transcript = ChatTranscript()
        transcript.startProcedure(name: "monthly-report", steps: [(title: "集める", detail: "{folder}/*.md"), (title: "書き出す", detail: "{output}")])
        transcript.apply(.stepStarted(0, detail: "reports/*.md"))
        transcript.apply(.progress(0, "3 / 8"))
        #expect(Self.progress(transcript)?.steps.map(\.status) == [.running, .waiting])
        #expect(Self.progress(transcript)?.steps.map(\.detail) == ["reports/*.md", "{output}"])
        #expect(Self.progress(transcript)?.steps[0].note == "3 / 8")
        transcript.apply(.stepFinished(0, seconds: 1.24))
        transcript.apply(.stepStarted(1, detail: "報告.docx"))
        transcript.apply(.stepFinished(1, seconds: 0.5))
        transcript.apply(.finished(ProcedureResult(summary: "8 件を読み、報告.docx を書きました（2 段、1.8 秒）", outputs: ["報告.docx"], seconds: 1.8)))
        let done = Self.progress(transcript)
        #expect(done?.steps.map(\.status) == [.done, .done])
        #expect(done?.steps.map(\.note) == ["1.2 秒", "0.5 秒"])
        #expect(done?.result?.outputs == ["報告.docx"])
        #expect(transcript.messages[0].text == "monthly-report")

        transcript.startProcedure(name: "weekly", steps: [(title: "集める", detail: "*.md")])
        transcript.apply(.stepStarted(0, detail: "*.md"))
        transcript.failProcedure("見つかりません")
        #expect(Self.progress(transcript)?.steps.map(\.status) == [.failed])
        #expect(Self.progress(transcript)?.error == "見つかりません")
        guard case .procedure(let first) = transcript.messages[0].kind else { return }
        #expect(first == done, "the first card stays as it was")
    }

    static func progress(_ transcript: ChatTranscript) -> ProcedureProgress? {
        if case .procedure(let progress)? = transcript.messages.last?.kind { progress } else { nil }
    }
}
