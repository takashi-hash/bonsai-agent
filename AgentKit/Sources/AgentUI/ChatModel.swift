import AgentCore
import Foundation
import Observation
import ToolKit

/// State of the chat screen: starts the current conversation (from its history when it was used
/// before), sends messages, feeds the answer's events into the transcript, takes back tool calls,
/// and moves between the conversations of `ConversationList`, saving the transcript and the
/// model's history into the record each time. Reaches the model only through `AgentConversation`
/// and the files only through `ChangeUndoing`, so tests drive it with stand-ins.
@MainActor
@Observable
final class ChatModel {
    enum Status: Equatable {
        case loading
        case ready
        case failed(String)
    }

    /// Starts the conversation the chat talks to, from the record (its history, and the app's
    /// saved computation of it when there is one).
    typealias Start = @Sendable (ConversationRecord) async throws -> any AgentConversation

    private(set) var transcript: ChatTranscript
    private(set) var status: Status = .loading
    private(set) var isAnswering = false
    private(set) var isUndoing = false
    var input = ""

    let conversations: ConversationList
    private let start: Start
    private let undoer: (any ChangeUndoing)?
    private var conversation: (any AgentConversation)?
    /// The answer being written, so the person can stop it.
    private var answering: Task<Void, Never>?
    /// Tool calls the person took back since the last message. The model is told with the next
    /// message, so it does not count on changes that are gone.
    private var undoneSinceLastMessage: [String] = []

    init(undoer: (any ChangeUndoing)? = nil, conversations: ConversationList = ConversationList(), start: @escaping Start) {
        self.undoer = undoer
        self.conversations = conversations
        self.transcript = conversations.current.transcript
        self.start = start
    }

    var messages: [ChatTranscript.Message] { transcript.messages }

    var canSend: Bool {
        status == .ready && !isAnswering && !isUndoing && !input.allSatisfy(\.isWhitespace)
    }

    /// Not while answering: the model may still be using the files.
    var canUndo: Bool {
        !isAnswering && !isUndoing
    }

    /// Starts the current conversation; after a failure, tries again. A conversation used before
    /// starts from its history (read again with the first message).
    func begin() async {
        guard conversation == nil else { return }
        status = .loading
        do {
            let started = try await start(conversations.current)
            conversation = started
            conversations.session = started
            status = .ready
        } catch {
            status = .failed("\(error)")
        }
    }

    /// Starts over in a new conversation; the old one stays in the list.
    func newConversation() async {
        guard !isAnswering else { return }
        conversations.startNew()
        await show(conversations.current)
    }

    /// Shows another conversation and starts it from its history.
    func open(_ id: UUID) async {
        guard !isAnswering, id != conversations.currentID, let record = conversations.record(id) else { return }
        conversations.open(id)
        await show(record)
    }

    /// Removes a conversation; when it was the one shown, the one used last is shown.
    func delete(_ id: UUID) async {
        guard !isAnswering else { return }
        let wasCurrent = id == conversations.currentID
        conversations.remove(id)
        if wasCurrent { await show(conversations.current) }
    }

    private func show(_ record: ConversationRecord) async {
        conversation = nil
        conversations.session = nil
        transcript = record.transcript
        undoneSinceLastMessage = []
        await begin()
    }

    /// Puts an address ("@web", "/weather") and a space in front of the input, once.
    func insertAddress(_ address: String) {
        let prefix = address + " "
        guard !input.hasPrefix(prefix) else { return }
        input = prefix + input
    }

    /// Returns the task that runs the answer, so tests can wait for it.
    @discardableResult
    func send() -> Task<Void, Never>? {
        guard canSend, let conversation else { return nil }
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        input = ""
        transcript.addUserMessage(text)
        let message = undoneSinceLastMessage.map { "［ユーザーが元に戻した操作: \($0)］\n" }.joined() + text
        undoneSinceLastMessage = []
        isAnswering = true
        let task = Task {
            do {
                for try await event in conversation.send(message) {
                    transcript.apply(event)
                    if case .toolFinished(let call, _, _) = event, let undoer, await undoer.canUndo(callID: call.id) {
                        transcript.markUndoable(call.id)
                    }
                }
            } catch where !Task.isCancelled {
                transcript.addNotice("エラー: \(error)", isError: true)
            } catch {}
            if Task.isCancelled {
                transcript.stopRunningTools()
                transcript.addNotice("止めました")
            }
            await save(history: conversation.history())
            isAnswering = false
            answering = nil
        }
        answering = task
        return task
    }

    /// Keeps the record up to date with what is on screen and what the model saw.
    private func save(history: [HistoryEntry]) {
        var record = conversations.current
        record.transcript = transcript
        record.history = history
        conversations.update(record)
    }

    /// Stops the answer being written, and with it a tool that is running (a page that is loading).
    func stop() {
        answering?.cancel()
    }

    /// Takes back what the tool call on this row changed. Returns the task, so tests can wait for it.
    @discardableResult
    func undo(_ id: UUID) -> Task<Void, Never>? {
        guard canUndo, let undoer, let row = messages.first(where: { $0.id == id }), row.undo == .available else {
            return nil
        }
        isUndoing = true
        return Task {
            do {
                try await undoer.undo(callID: id)
                transcript.markUndone(id)
                undoneSinceLastMessage.append([row.text, row.detail].compactMap { $0 }.joined(separator: " "))
            } catch {
                transcript.addNotice("元に戻せませんでした: \(error)", isError: true)
            }
            if let conversation { await save(history: conversation.history()) }
            isUndoing = false
        }
    }
}
