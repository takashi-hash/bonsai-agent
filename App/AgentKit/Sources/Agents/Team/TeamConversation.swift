import Foundation
import AgentCore
import AgentFiles
import ToolKit

/// The conversation the person talks to. Messages go to the parent, except "@name …", which goes
/// straight to that child (no pass of the parent, so no extra time), and "/name …", which goes to
/// the parent with that skill's steps in front of it (the chat sees the read, as if the parent had
/// asked for it). The parent is told what a child was asked and answered in front of its next
/// message; as that answer may repeat a web page, the parent's next answer counts as having read
/// untrusted text (see TurnRecord). Notes the chat puts in front of a message (「［定型処理 … を
/// 実行しました］」, an undo) are for the parent: they are kept for its next message when the
/// message itself goes to a child.
actor TeamConversation: AgentConversation {
    private let parent: any AgentConversation
    private let children: [ChildAgent]
    private let skills: [SkillDefinition]
    private let start: ChildAgent.Start
    /// What the parent is told with its next message.
    private var notes: [String] = []

    init(parent: any AgentConversation, children: [ChildAgent], skills: [SkillDefinition], start: @escaping ChildAgent.Start) {
        self.parent = parent
        self.children = children
        self.skills = skills
        self.start = start
    }

    nonisolated func send(_ text: String) -> AsyncThrowingStream<AgentEvent, Error> {
        AnswerStream.run { try await self.answer(text, into: $0) }
    }

    /// The parent's history: what a child was asked and answered reaches it as a note.
    func history() async -> [HistoryEntry] {
        await parent.history()
    }

    func saveCache(to file: URL, conversation id: String) async throws {
        try await parent.saveCache(to: file, conversation: id)
    }

    private func answer(_ text: String, into continuation: AnswerStream.Continuation) async throws {
        let (given, request) = Self.notesAndRequest(in: text)
        let call = DirectCall(request)
        if case .agent(let name, let task)? = call, let child = children.first(where: { $0.name == name }) {
            var answer = ""
            for try await event in try await start(child).send(task) {
                if case .text(let piece) = event { answer += piece }
                continuation.yield(event)
            }
            notes += given
            notes.append(ChildReport.directNote(agent: child.name, task: task, answer: answer))
        } else if case .skill(let name, let task)? = call, let skill = skills.first(where: { $0.name == name }) {
            let read = UseSkillTool.invocation(skill)
            continuation.yield(.toolStarted(read))
            continuation.yield(.toolFinished(read, result: UseSkillTool.steps(of: skill), seconds: 0))
            try await tellParent((given + [Self.message(with: skill, task: task)]).joined(separator: "\n"), given: skill, into: continuation)
        } else {
            try await tellParent(text, into: continuation)
        }
    }

    /// The notes for the parent in front of the message, and the message itself. Each note is
    /// 「［…］」 from the start of a line to the end of one, as the chat writes them; one may run over
    /// several lines (a reply from another Mac), whose text has its ］ escaped, so no line inside
    /// it ends with one.
    static func notesAndRequest(in text: String) -> (notes: [String], request: String) {
        var lines = text.split(separator: "\n", omittingEmptySubsequences: false)[...]
        var notes: [String] = []
        while lines.first?.hasPrefix("［") == true, let end = lines.firstIndex(where: { $0.hasSuffix("］") }) {
            notes.append(lines[...end].joined(separator: "\n"))
            lines = lines[(end + 1)...]
        }
        return (notes, lines.joined(separator: "\n"))
    }

    /// The message for the parent when the person named a skill: the steps, the request (a skill
    /// alone means to follow them), and last, where the model starts writing, that the steps are
    /// already here: with that said only at the top, the model read the same skill again with
    /// use_skill (seen in the evals).
    static func message(with skill: SkillDefinition, task: String) -> String {
        "［ユーザーが指定したスキル \(skill.name) の手順］\n\(skill.steps)\n\n"
            + (task.isEmpty ? "この手順を進めてください" : task)
            + "\n［上の手順は読み込み済み。use_skill を呼ばずに、この手順で進める］"
    }

    /// - given: the skill whose steps are in the message, so use_skill does not read them again.
    private func tellParent(
        _ text: String, given: SkillDefinition? = nil, into continuation: AnswerStream.Continuation
    ) async throws {
        let turn = TurnRecord()
        if !notes.isEmpty { turn.noteUntrustedText() }
        if let given { turn.remember(UseSkillTool.givenKey(given.name)) }
        let message = (notes + [text]).joined(separator: "\n")
        notes = []
        try await ToolCallContext.$turn.withValue(turn) {
            for try await event in parent.send(message) { continuation.yield(event) }
        }
    }
}
