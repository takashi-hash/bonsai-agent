import AgentCore
import FileTools
import ToolKit

/// How a procedure's 子に頼む step asks a child agent: a new conversation of its own on the run's
/// workspace (so its file tools follow the run's folders and approvals, and what it changes is
/// recorded under the run, like the run's own writes), the task with the form the report must take
/// (ChildRequest, as the parent's ask_agent sends it, without the file note: the run itself writes
/// the file), its tool calls passed on as the step's progress, and its answer returned whole: it
/// becomes the text of the steps after, not a parent's context, so nothing is cut.
enum ChildAsk {
    /// - team: the children as they fit a run's workspace (Assistant.team).
    static func make(host: ModelHost, team: @escaping @Sendable (FileWorkspace) -> Team) -> ProcedureRunner.AskAgent {
        { name, task, workspace, progress in
            guard let child = team(workspace).children.first(where: { $0.name == name }) else {
                throw ProcedureError.unknownAgent(name)
            }
            var report = ""
            for try await event in try await child.setup.start(on: host).send(ChildRequest.forChild(task, writesFiles: false)) {
                switch event {
                case .text(let piece): report += piece
                case .toolStarted(let call): progress(line(call))
                default: break
                }
            }
            return report.trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }

    /// How far a value is shown in a progress line.
    static let argumentCharacters = 40

    /// "ページを開く http://…": the tool's name for people and its first text argument (by name), cut short.
    static func line(_ call: ToolInvocation) -> String {
        let texts = call.arguments.compactMap { key, value -> (key: String, text: String)? in
            if case .string(let text) = value { (key, text) } else { nil }
        }
        guard let first = texts.min(by: { $0.key < $1.key })?.text else { return call.displayName }
        let value = first.replacingOccurrences(of: "\n", with: " ")
        let shown = value.count > argumentCharacters ? String(value.prefix(argumentCharacters)) + "…" : value
        return "\(call.displayName) \(shown)"
    }
}
