import AgentCore
import Testing

@testable import Agents

/// The new conversation starts from the model's summary (as a note with a short answer, so the
/// roles alternate) and from the last turn when that is short.
struct AssistantCompactorTests {
    let lastTurn: [HistoryEntry] = [.user("締切は？"), .assistant("3月10日です。", calls: [])]

    @Test func startsFromTheSummaryAndTheLastTurn() async throws {
        let history = try await AssistantCompactor().handover(
            from: AnsweringConversation(answer: " 目的: 予定の確認\nしたこと: plan.txt を読んだ\n"),
            history: [.user("plan.txt を読んで"), .assistant("読みました", calls: [])] + lastTurn)

        #expect(
            history == [
                .user("［ここまでの会話の要約。この続きとして答える］\n目的: 予定の確認\nしたこと: plan.txt を読んだ"),
                .assistant("要約を確認しました。続きをどうぞ。", calls: []),
            ] + lastTurn)
    }

    @Test func aLongLastTurnIsLeftToTheSummary() {
        let read = ToolCallRecord(id: "c", name: "read_file", arguments: [:])
        let long: [HistoryEntry] = [
            .user("読んで"), .assistant("", calls: [read]), .tool(result: String(repeating: "あ", count: 3_001), call: read),
            .assistant("読みました", calls: []),
        ]

        #expect(AssistantCompactor.lastTurn(of: long).isEmpty)
        #expect(AssistantCompactor.lastTurn(of: lastTurn) == lastTurn)
    }
}
