import MLXLMCommon
import Testing

@testable import AgentCore

/// The handler an answer's tool calls go through.
struct ToolDispatcherTests {
    /// A child agent's answer is made while a tool of the asking answer runs: its handler finds
    /// that answer's budget and spends from it (its own limit is ToolCallBudget's rule).
    @Test func anAnswerMadeInsideAnotherAnswersCallSpendsItsCalls() async throws {
        let outer = ToolCallBudget()
        for _ in 0..<(ToolCallBudget.perTurn - 4) { _ = try await outer.spend() }
        let events = AsyncThrowingStream<AgentEvent, Error>.makeStream()
        let handler = ToolCallBudget.$current.withValue(outer) {
            ToolDispatcher(tools: [EchoTool()]).handler(reporting: events.continuation)
        }
        let call = ToolCall(function: .init(name: "echo", arguments: ["text": JSONValue.string("やあ")]))

        for _ in 0..<4 {
            #expect(try await handler(call) == "やあ")
        }
        #expect(try await handler(call).hasPrefix("エラー: この回答でツールを\(ToolCallBudget.perTurn)回使いました"))
    }
}
