import MLXLMCommon
import Testing
import ToolKit

@testable import AgentCore

/// The handler an answer's tool calls go through.
struct ToolDispatcherTests {
    /// A child agent's answer is made while a tool of the asking answer runs: its handler finds
    /// that answer's budget and takes its share of it (half of what is left: ToolCallBudget).
    @Test func anAnswerMadeInsideAnotherAnswersCallSpendsAShareOfItsCalls() async throws {
        let outer = ToolCallBudget()
        for _ in 0..<(ToolCallBudget.perTurn - 4) { _ = try await outer.spend() }
        let events = AsyncThrowingStream<AgentEvent, Error>.makeStream()
        let handler = ToolCallBudget.$current.withValue(outer) {
            ToolDispatcher(tools: [EchoTool()]).handler(reporting: events.continuation)
        }
        let call = ToolCall(function: .init(name: "echo", arguments: ["text": JSONValue.string("やあ")]))

        #expect(try await handler(call) == "やあ")
        #expect(try await handler(call) == "やあ")
        #expect(try await handler(call).hasPrefix("エラー: この仕事でツールを2回使いました"))
    }
}
