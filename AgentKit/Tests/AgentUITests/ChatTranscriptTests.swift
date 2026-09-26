import AgentCore
import Testing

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
}
