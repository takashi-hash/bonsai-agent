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
        case .inside:
            break  // the child's answer reaches the chat as the parent's tool result
        case .finished(let stats):
            if let index = messages.lastIndex(where: { $0.kind == .assistant }) {
                messages[index].detail = String(format: "%.1f 秒", stats.seconds)
            }
        }
    }

    private mutating func startTool(_ call: ToolInvocation, isNested: Bool) {
        messages.append(
            Message(
                id: call.id, kind: .tool(running: true), text: call.displayName, detail: ToolCallSummary.argument(of: call),
                symbol: call.symbol, isNested: isNested))
    }

    private mutating func finishTool(_ call: ToolInvocation, result: String) {
        guard let index = messages.firstIndex(where: { $0.id == call.id }) else { return }
        messages[index].kind = .tool(running: false)
        messages[index].detail = ToolCallSummary.finished(call, result: result)
    }
}
