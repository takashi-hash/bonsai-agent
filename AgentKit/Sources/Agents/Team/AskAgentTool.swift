import AgentCore
import FileTools
import ToolKit

/// Asks a child agent to do one task in a new conversation of its own (the task with the form the
/// report must take, ChildRequest), and returns its answer as a report (ChildReport). Only the
/// listed children are in the description (the model chooses from them); a child the person named
/// is asked too. The child's tool calls are passed on to the chat while it works
/// (ToolEventRelay). It runs inside this call, so its changes are undone with this call, and the
/// pages it reads and what the person refused count for the rest of the parent's answer (see
/// ToolRunner). After a refusal, the same child is not asked again in this answer, like a refused
/// card is not shown again. When the child's conversation ends with an error of its own (its model
/// called a tool the child lacks), the parent is told whose work stopped and what to do instead;
/// when it was ended for calling tools past its calls, the parent gets what its tools had returned.
struct AskAgentTool: AgentTool {
    /// What the model chooses from: one line each in the description.
    let listed: [ChildAgent]
    /// Every child that can be asked.
    let all: [ChildAgent]
    let start: ChildAgent.Start

    let name = "ask_agent"
    let displayName = "エージェントに頼む"
    let symbol = "person.2"
    var description: String {
        ToolMenu.description("ほかのエージェントに仕事を頼み、報告を受け取る。頼める相手:", listed.map { ($0.name, $0.description) })
    }
    let parameters: [ToolParameter] = [
        .required("agent", .string, "頼む相手の名前"),
        .required("task", .string, "頼む仕事。相手はこの会話を見ていないので、目的・範囲・知りたいこと・書き出す先があればそのパスをすべて書く"),
    ]

    func call(_ arguments: ToolArguments) async throws -> String {
        let name = try arguments.string("agent")
        let task = try arguments.string("task")
        guard let child = all.first(where: { $0.name == name }) else {
            throw TeamError.unknownAgent(name, known: listed.map(\.name))
        }
        let turn = ToolCallContext.turn
        let refusedKey = "refused-agent:\(name)"
        guard turn?.remembers(refusedKey) != true else { throw TeamError.refusedBefore(name) }
        let refusalsBefore = turn?.refusals ?? 0
        var answer = ""
        var results: [(call: String, result: String)] = []
        var stoppedAfter: Int?
        let request = ChildRequest.forChild(task, writesFiles: child.setup.tools.contains { $0 is CreateFileTool })
        do {
            for try await event in try await start(child).send(request) {
                if case .text(let piece) = event {
                    answer += piece
                } else {
                    if case .toolFinished(let call, let result, _) = event {
                        results.append((call.shownArgument.map { "\(call.name) \($0)" } ?? call.name, result))
                    }
                    ToolEventRelay.pass(event)
                }
            }
        } catch AgentError.missingTool(let tool, let has) {
            // The parent reads an error as the result of its own call: say whose work stopped and
            // what to do, or it takes the reason for a mistake of its own, or asks the same again.
            throw TeamError.childLacksTool(name, tool: tool, has: has)
        } catch AgentError.tooManyToolCalls(let limit) {
            // No report was written; what its tools returned in the calls that were run is not lost.
            stoppedAfter = limit
        } catch let error as AgentError {
            throw TeamError.childStopped(name, reason: error.description)
        }
        let refused = (turn?.refusals ?? 0) > refusalsBefore
        if refused { turn?.remember(refusedKey) }
        if let stoppedAfter {
            return ChildReport.unfinished(from: name, results: Array(results.prefix(stoppedAfter)), refused: refused)
        }
        return ChildReport.forParent(from: name, answer: answer, refused: refused)
    }
}
