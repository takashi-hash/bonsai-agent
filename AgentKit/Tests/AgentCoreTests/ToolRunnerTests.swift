import Foundation
import Testing
import ToolKit

@testable import AgentCore

/// Tool results and failures both come back as text for the model.
struct ToolRunnerTests {
    let tools: [String: any AgentTool] = ["echo": EchoTool(), "call_id": CallIDTool()]

    @Test func runsTheNamedTool() async {
        let result = await ToolRunner.run(name: "echo", arguments: ToolArguments(["text": .string("やあ")]), tools: tools, callID: UUID(), turn: TurnRecord())
        #expect(result == "やあ")
    }

    @Test func anUnknownToolIsReportedAsText() async {
        let result = await ToolRunner.run(name: "nope", arguments: ToolArguments([:]), tools: tools, callID: UUID(), turn: TurnRecord())
        #expect(result.hasPrefix("エラー"))
    }

    @Test func aFailingToolIsReportedAsText() async {
        let result = await ToolRunner.run(name: "echo", arguments: ToolArguments([:]), tools: tools, callID: UUID(), turn: TurnRecord())
        #expect(result.hasPrefix("エラー"))
        #expect(result.contains("text"))
    }

    /// What a tool records under the id is what the chat's 元に戻す button for the call takes back;
    /// the record carries what earlier calls in the answer did.
    @Test func theToolKnowsItsCallAndItsAnswer() async {
        let id = UUID()
        let result = await ToolRunner.run(name: "call_id", arguments: ToolArguments([:]), tools: tools, callID: id, turn: TurnRecord())
        #expect(result == "\(id.uuidString) 記録あり")
    }

    /// A child agent's tools run inside the parent's call: what they change is recorded under that
    /// call (undone with it), what they see goes into the parent's answer record, and their calls
    /// count toward the parent's answer.
    @Test func aCallMadeInsideAnotherCallBelongsToIt() async {
        let outer = UUID()
        let outerTurn = TurnRecord()
        let outerBudget = ToolCallBudget()
        func runInside() async -> String {
            await ToolCallContext.$callID.withValue(outer) {
                await ToolCallContext.$turn.withValue(outerTurn) {
                    await ToolCallBudget.$current.withValue(outerBudget) {
                        await ToolRunner.run(name: "call_id", arguments: ToolArguments([:]), tools: tools, callID: UUID())
                    }
                }
            }
        }

        #expect(await runInside() == "\(outer.uuidString) 記録あり")
        #expect(outerTurn.remembers("call_id"))
        while await outerBudget.spend() == nil {}
        #expect(await runInside().contains("ツールを\(ToolCallBudget.perTurn)回使いました"))
    }
}
