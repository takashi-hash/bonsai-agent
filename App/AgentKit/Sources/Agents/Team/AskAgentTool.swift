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
/// called a tool the child lacks, or went on calling past its calls), the parent is told whose work
/// stopped and what to do instead.
/// The paired Macs are offered after the children, by their handles ("mac:Studio"; MacAsk): a name
/// that is no child's is looked for among them. A child's name never has a ":", so "mac:…" is never
/// a child; a child called "mac" goes before the "mac" that means the only paired Mac.
struct AskAgentTool: AgentTool {
    /// What the model chooses from: one line each in the description.
    let listed: [ChildAgent]
    /// Every child that can be asked.
    let all: [ChildAgent]
    /// The paired Macs it asks too; nil where none may be asked (a conversation that answers
    /// another Mac's request: requests do not chain).
    let macs: MacAsk?
    let start: ChildAgent.Start

    init(listed: [ChildAgent], all: [ChildAgent], macs: MacAsk? = nil, start: @escaping ChildAgent.Start) {
        self.listed = listed
        self.all = all
        self.macs = macs
        self.start = start
    }

    let name = "ask_agent"
    let displayName = "エージェントに頼む"
    let symbol = "person.2"
    /// With a Mac listed, a last line says how this Mac's files go along (MacAsk.filesNote); a start
    /// without Macs reads none of it.
    var description: String {
        let menu = ToolMenu.description("ほかのエージェントに仕事を頼み、報告を受け取る。頼める相手:", listed.map { ($0.name, $0.description) } + (macs?.menu ?? []))
        guard macs?.listed.isEmpty == false else { return menu }
        return menu + "\n" + MacAsk.filesNote
    }
    let parameters: [ToolParameter] = [
        .required("agent", .string, "頼む相手の名前"),
        .required("task", .string, "頼む仕事。相手はこの会話を見ていないので、目的・範囲・知りたいこと・書き出す先があればそのパスをすべて書く"),
    ]

    func call(_ arguments: ToolArguments) async throws -> String {
        let name = try arguments.string("agent")
        let task = try arguments.string("task")
        if let child = all.first(where: { $0.name == name }) { return try await ask(child, task) }
        let now = await macs?.asking.macs() ?? []
        if let macs, let mac = try macs.find(name, among: now) { return try await macs.ask(task, of: mac) }
        throw TeamError.unknownAgent(name, known: listed.map(\.name) + now.map(\.handle))
    }

    private func ask(_ child: ChildAgent, _ task: String) async throws -> String {
        let name = child.name
        let turn = ToolCallContext.turn
        let refusedKey = "refused-agent:\(name)"
        guard turn?.remembers(refusedKey) != true else { throw TeamError.refusedBefore(name) }
        let refusalsBefore = turn?.refusals ?? 0
        var answer = ""
        let request = ChildRequest.forChild(task, writesFiles: child.setup.tools.contains { $0 is CreateFileTool })
        do {
            for try await event in try await start(child).send(request) {
                if case .text(let piece) = event {
                    answer += piece
                } else {
                    ToolEventRelay.pass(event)
                }
            }
        } catch AgentError.missingTool(let tool, let has) {
            // The parent reads an error as the result of its own call: say whose work stopped and
            // what to do, or it takes the reason for a mistake of its own, or asks the same again.
            throw TeamError.childLacksTool(name, tool: tool, has: has)
        } catch let error as AgentError {
            throw TeamError.childStopped(name, reason: error.description)
        }
        let refused = (turn?.refusals ?? 0) > refusalsBefore
        if refused { turn?.remember(refusedKey) }
        return ChildReport.forParent(from: name, answer: answer, refused: refused)
    }
}
