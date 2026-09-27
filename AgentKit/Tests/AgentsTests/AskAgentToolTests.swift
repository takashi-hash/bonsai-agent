import Testing
import ToolKit

@testable import AgentCore
@testable import Agents

/// Asking a child: its steps are passed on to the chat, its answer comes back as a short report.
struct AskAgentToolTests {
    @Test func returnsTheChildsAnswerAsAReportAndPassesOnItsSteps() async throws {
        let step = ToolInvocation(name: "open_page", displayName: "ページを開く", arguments: [:])
        let answer = String(repeating: "晴", count: ChildReport.limit + 1)
        let tool = AskAgentTool(listed: [ChildAgent.stub("web")], all: [ChildAgent.stub("web")]) { _ in
            ScriptedChild(events: [.toolStarted(step), .toolFinished(step, result: "本文", seconds: 0.1), .text(answer)])
        }
        let log = EventLog()

        let report = try await ToolEventRelay.$relay.withValue({ log.add($0) }) {
            try await tool.call(ToolArguments(["agent": .string("web"), "task": .string("明日の横浜の天気")]))
        }

        #expect(log.all == ["started open_page", "finished open_page"])
        #expect(report.hasPrefix("［web からの報告"))
        #expect(report.hasSuffix(String(repeating: "晴", count: ChildReport.limit) + "…（以下略）"))
    }

    /// The task reaches the child with the form its report must take, so it compresses its findings
    /// itself (the parent's cut is only the insurance).
    @Test func theChildIsAskedTheTaskWithTheFormOfTheReport() async throws {
        let child = RecordingConversation()
        let tool = AskAgentTool(listed: [ChildAgent.stub("web")], all: [ChildAgent.stub("web")]) { _ in child }

        _ = try await tool.call(ToolArguments(["agent": .string("web"), "task": .string("横浜の天気")]))

        #expect(await child.messages == ["横浜の天気\n［報告の形: 「結論」「根拠」「出典」「未確認」の 4 つの見出しで、全体で 600 字以内］"])
    }

    /// Only the listed children are offered; one the person named can still be asked.
    @Test func aChildThatIsNotListedCanStillBeAskedByName() async throws {
        let tool = AskAgentTool(listed: [], all: [ChildAgent.stub("web")]) { _ in ScriptedChild(events: [.text("晴れ")]) }

        #expect(!tool.description.contains("web"))
        #expect(try await tool.call(ToolArguments(["agent": .string("web"), "task": .string("天気")])).contains("晴れ"))
    }

    /// A child's summary can lose that the person said no; the report says it, and the same child
    /// is not asked again in this answer (seen in evals: the parent asked the child to get around it).
    @Test func aRefusalDuringTheWorkIsReportedAndTheChildIsNotAskedAgain() async throws {
        let tool = AskAgentTool(listed: [ChildAgent.stub("web")], all: [ChildAgent.stub("web")]) { _ in ScriptedChild(events: [.text("送信できませんでした")], refuses: true) }
        let order = ToolArguments(["agent": .string("web"), "task": .string("ボールペンを注文して")])

        try await ToolCallContext.$turn.withValue(TurnRecord()) {
            let report = try await tool.call(order)
            #expect(report.hasSuffix("別の方法を試さず、そのことを日本語でユーザーに伝えてください］"))
            await #expect(throws: TeamError.self) { try await tool.call(order) }
        }
    }
}
