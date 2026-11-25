import AgentCore
import Foundation

/// The messages shown in the chat, built from what the person sent and the conversation's events.
/// A plain value with no timing or I/O, so every display rule is unit-tested directly.
struct ChatTranscript: Equatable, Sendable, Codable {
    struct Message: Identifiable, Equatable, Sendable, Codable {
        enum Kind: Equatable, Codable {
            case user
            case assistant
            case tool(running: Bool)
            /// A line from the app itself: an error, or a note such as "止めました".
            case notice(isError: Bool)
            /// A procedure the person started; its card follows the steps.
            case procedure(ProcedureProgress)
            /// The request another Mac sent, with the name it goes by: what a request conversation
            /// answers. The run's changes are recorded under its id, so its 元に戻す takes them back.
            case request(from: String)
            /// A request this conversation sent another Mac, with the name it goes by; its id is the
            /// session's, whose record (AskingSession) holds where it stands and what came back.
            case asked(to: String)
        }

        /// Whether a tool call's changes can be taken back, or already were.
        enum Undo: Equatable, Codable {
            case available
            case done
        }

        let id: UUID
        var kind: Kind
        var text: String
        /// Assistant: time taken. Tool: its main argument and result.
        var detail: String?
        var undo: Undo?
        /// Tool: the SF Symbol shown in front of the call.
        var symbol: String?
        /// A tool call a child agent made while the parent's call above it ran; shown indented.
        /// Its changes are undone with that call.
        var isNested = false

        init(
            id: UUID = UUID(), kind: Kind, text: String, detail: String? = nil, symbol: String? = nil,
            isNested: Bool = false
        ) {
            self.id = id
            self.kind = kind
            self.text = text
            self.detail = detail
            self.symbol = symbol
            self.isNested = isNested
        }
    }

    private(set) var messages: [Message] = []

    mutating func addUserMessage(_ text: String) {
        messages.append(Message(kind: .user, text: text))
    }

    mutating func addNotice(_ text: String, isError: Bool = false) {
        messages.append(Message(kind: .notice(isError: isError), text: text))
    }

    /// Opens a request conversation with the other Mac's request: its text as the other person
    /// wrote it, and the attached files as the run's model reads their paths. Returns the row's id,
    /// which the run records its changes under.
    @discardableResult
    mutating func addRequest(_ text: String, from name: String, files: [String]) -> UUID {
        let message = Message(kind: .request(from: name), text: text, detail: files.isEmpty ? nil : "添付: " + files.joined(separator: "、"))
        messages.append(message)
        return message.id
    }

    /// The card of a request sent to another Mac: what the person asked, under the session's id.
    mutating func addAsked(_ session: AskingSession) {
        messages.append(Message(id: session.id, kind: .asked(to: session.peerName), text: session.task))
    }

    /// The card of a request the agent sent another Mac, in place of the tool call that sent it: the
    /// card shows the request, where it stands and what came back, so the call's row would only say
    /// the same again. The call's end then finds no row and changes nothing.
    private mutating func showAsked(_ session: UUID, to name: String, task: String, inPlaceOf call: UUID) {
        let card = Message(id: session, kind: .asked(to: name), text: task)
        if let index = messages.firstIndex(where: { $0.id == call }) {
            messages[index] = card
        } else {
            messages.append(card)
        }
    }

    /// The answer as the chat shows it: each of the assistant's messages, a paragraph each (the
    /// tool rows between them left out).
    var answer: String {
        messages.filter { $0.kind == .assistant }.map { $0.text.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }.joined(separator: "\n\n")
    }

    /// After the person stopped the answer: tools still shown as running were stopped.
    mutating func stopRunningTools() {
        for index in messages.indices where messages[index].kind == .tool(running: true) {
            messages[index].kind = .tool(running: false)
        }
    }

    /// Offers 元に戻す on the row of a tool call that changed something.
    mutating func markUndoable(_ id: UUID) {
        if let index = messages.firstIndex(where: { $0.id == id }) { messages[index].undo = .available }
    }

    mutating func markUndone(_ id: UUID) {
        if let index = messages.firstIndex(where: { $0.id == id }) { messages[index].undo = .done }
    }

    mutating func apply(_ event: AgentEvent) {
        switch event {
        case .text(let piece):
            if messages.last?.kind != .assistant {
                // Whitespace between a tool call and the answer should not open an empty bubble.
                guard !piece.allSatisfy(\.isWhitespace) else { return }
                messages.append(Message(kind: .assistant, text: ""))
            }
            messages[messages.count - 1].text += piece
        case .toolStarted(let call):
            startTool(call, isNested: false)
        case .toolFinished(let call, let result, _):
            finishTool(call, result: result)
        case .inside(_, .toolStarted(let call)):
            startTool(call, isNested: true)
        case .inside(_, .toolFinished(let call, let result, _)):
            finishTool(call, result: result)
        case .inside(let call, .askedMac(let session, let name, let task)):
            showAsked(session, to: name, task: task, inPlaceOf: call.id)
        case .inside:
            break  // the child's answer reaches the chat as the parent's tool result
        case .askedMac:
            break  // comes only inside the call that sent the request
        case .waitingForModel:
            break  // shown by ChatModel while it lasts (順番待ち), not kept in the chat
        case .reading:
            break  // shown by ChatModel while it lasts, not kept in the chat
        case .finished(let stats):
            if let index = messages.lastIndex(where: { $0.kind == .assistant }) {
                messages[index].detail = ElapsedTime.text(stats.seconds)
            }
        }
    }

    /// Opens the card of a procedure the person started; the runner's events then move it along.
    /// Returns the card's id: what the run changes is recorded under it, so 元に戻す works by it.
    @discardableResult
    mutating func startProcedure(name: String, steps: [(title: String, detail: String)]) -> UUID {
        let message = Message(kind: .procedure(ProcedureProgress(name: name, steps: steps)), text: name)
        messages.append(message)
        return message.id
    }

    mutating func apply(_ event: ProcedureEvent) {
        updateProcedure { $0.apply(event) }
    }

    /// The run ended with an error: the step that was running is marked, and the message shown.
    mutating func failProcedure(_ message: String) {
        updateProcedure { $0.fail(message) }
    }

    /// After the person stopped the run: the step that was running is marked as stopped.
    mutating func stopProcedure() {
        updateProcedure { $0.stop() }
    }

    private mutating func startTool(_ call: ToolInvocation, isNested: Bool) {
        messages.append(
            Message(
                id: call.id, kind: .tool(running: true), text: call.displayName, detail: call.shownArgument,
                symbol: call.symbol, isNested: isNested))
    }

    private mutating func finishTool(_ call: ToolInvocation, result: String) {
        guard let index = messages.firstIndex(where: { $0.id == call.id }) else { return }
        messages[index].kind = .tool(running: false)
        messages[index].detail = ToolCallSummary.finished(call, result: result)
    }

    /// Changes the last procedure's card: the one running (there is one run at a time).
    private mutating func updateProcedure(_ change: (inout ProcedureProgress) -> Void) {
        guard let index = messages.lastIndex(where: { if case .procedure = $0.kind { true } else { false } }),
            case .procedure(var progress) = messages[index].kind
        else { return }
        change(&progress)
        messages[index].kind = .procedure(progress)
    }
}
