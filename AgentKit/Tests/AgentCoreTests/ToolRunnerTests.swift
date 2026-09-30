import Foundation
import Testing
import ToolKit

@testable import AgentCore

/// Tool results and failures both come back as text for the model.
struct ToolRunnerTests {
    let tools: [String: any AgentTool] = ["echo": EchoTool(), "call_id": CallIDTool()]

    @Test func runsTheNamedTool() async throws {
        let result = try await ToolRunner.run(name: "echo", arguments: ToolArguments(["text": .string("やあ")]), tools: tools, callID: UUID(), turn: TurnRecord())
        #expect(result == "やあ")
    }

    @Test func anUnknownToolIsReportedAsText() async throws {
        let result = try await ToolRunner.run(name: "nope", arguments: ToolArguments([:]), tools: tools, callID: UUID(), turn: TurnRecord())
        #expect(result.hasPrefix("エラー"))
    }

    @Test func aFailingToolIsReportedAsText() async throws {
        let result = try await ToolRunner.run(name: "echo", arguments: ToolArguments([:]), tools: tools, callID: UUID(), turn: TurnRecord())
        #expect(result.hasPrefix("エラー"))
        #expect(result.contains("text"))
    }

    /// What a tool records under the id is what the chat's 元に戻す button for the call takes back;
    /// the record carries what earlier calls in the answer did.
    @Test func theToolKnowsItsCallAndItsAnswer() async throws {
        let id = UUID()
        let result = try await ToolRunner.run(name: "call_id", arguments: ToolArguments([:]), tools: tools, callID: id, turn: TurnRecord())
        #expect(result == "\(id.uuidString) 記録あり")
    }

    /// A child agent's tools run inside the parent's call: what they change is recorded under that
    /// call (undone with it), and what they see goes into the parent's answer record.
    @Test func aCallMadeInsideAnotherCallBelongsToIt() async throws {
        let outer = UUID()
        let outerTurn = TurnRecord()
        let result = try await ToolCallContext.$callID.withValue(outer) {
            try await ToolCallContext.$turn.withValue(outerTurn) {
                try await ToolRunner.run(name: "call_id", arguments: ToolArguments([:]), tools: tools, callID: UUID())
            }
        }

        #expect(result == "\(outer.uuidString) 記録あり")
        #expect(outerTurn.remembers("call_id"))
    }

    /// An answer given inside a call (a child agent's) finds the budget of the answer the call
    /// belongs to: what it spends is spent there (how much it may take is ToolCallBudget's rule).
    @Test func anAnswerGivenInsideACallSpendsTheAnswersCalls() async throws {
        let budget = ToolCallBudget()
        let inner: [String: any AgentTool] = ["inner_answer": InnerAnswerTool(calls: ToolCallBudget.perTurn)]

        let allowed = try #require(
            Int(try await ToolRunner.run(name: "inner_answer", arguments: ToolArguments([:]), tools: inner, callID: UUID(), budget: budget)))

        var left = 0
        while try await budget.spend() == nil { left += 1 }
        #expect(allowed > 0)
        #expect(left == ToolCallBudget.perTurn - 1 - allowed)
    }
}
