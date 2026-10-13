import AgentCore
import AgentFiles
import Foundation
import Observation
import ToolKit

/// State of the chat screen: starts the current conversation (from its history when it was used
/// before), sends messages, feeds the answer's events into the transcript, takes back tool calls,
/// carries out the procedures the person starts (a card in the transcript), moves between the
/// conversations of `ConversationList`, saving the transcript and the model's history into the
/// record each time; past the limit it hands the conversation over to a new one
/// (ConversationHandover). Reaches the model only through `AgentConversation`, the procedures only
/// through `ProcedureRunning` and the files only through `ChangeUndoing`, so tests drive it with
/// stand-ins.
@MainActor
@Observable
final class ChatModel {
    enum Status: Equatable {
        case loading
        case ready
        /// The model's folder does not hold a pack the app can load: ModelSetupView shows how to
        /// put it there.
        case needsModel
        case failed(String)
    }

    /// Starts the conversation the chat talks to, from the record (its history, and the app's
    /// saved computation of it when there is one).
    typealias Start = @Sendable (ConversationRecord) async throws -> any AgentConversation

    /// How often the answer being written is redrawn at most (about 12 times a second).
    static let redrawInterval: Duration = .milliseconds(80)

    private(set) var transcript: ChatTranscript
    private(set) var status: Status = .loading
    private(set) var isAnswering = false
    private(set) var isUndoing = false
    /// A procedure the person started is being carried out.
    private(set) var isRunningProcedure = false
    /// How many tokens the model holds of this conversation; nil until its first answer.
    private(set) var contextTokens: Int?
    /// How far a long read of the message (or of a tool's result) has come; nil otherwise.
    private(set) var reading: ReadingProgress?
    var input = ""

    let conversations: ConversationList
    /// Carries the conversation over once it has grown past the limit; nil never does.
    let handover: ConversationHandover?
    private let start: Start
    private let undoer: (any ChangeUndoing)?
    /// Carries out the procedures the person starts; nil when the app has none.
    private let procedures: (any ProcedureRunning)?
    private var conversation: (any AgentConversation)?
    /// The answer being written, so the person can stop it.
    private var answering: Task<Void, Never>?
    /// The procedure being carried out, so the person can stop it.
    private var running: Task<Void, Never>?
    /// What the model is told in front of the next message: tool calls the person took back (so it
    /// does not count on changes that are gone) and procedures that ran (so it knows what they made).
    private var notesForNextMessage: [String] = []

    init(
        undoer: (any ChangeUndoing)? = nil, conversations: ConversationList = ConversationList(), compaction: Compaction? = nil,
        procedures: (any ProcedureRunning)? = nil, start: @escaping Start
    ) {
        self.undoer = undoer
        self.conversations = conversations
        self.handover = compaction.map(ConversationHandover.init)
        self.procedures = procedures
        self.transcript = conversations.current.transcript
        self.contextTokens = conversations.current.contextTokens
        self.start = start
    }

    var isCompacting: Bool { handover?.isRunning ?? false }

    /// Where the conversation is summed up and started over; nil when it never is.
    var contextLimit: Int? { handover?.compaction.limit }

    var messages: [ChatTranscript.Message] { transcript.messages }

    var canSend: Bool {
        status == .ready && !isAnswering && !isUndoing && !isCompacting && !isRunningProcedure
            && !input.allSatisfy(\.isWhitespace)
    }

    /// Not while answering or running a procedure: the files may still be in use.
    var canUndo: Bool {
        !isAnswering && !isUndoing && !isRunningProcedure
    }

    /// Whether another conversation can be shown now (a new one, another one, the next one after
    /// this is removed): not while this one is starting or in use (an answer, a procedure, an undo,
    /// the handover), which would then finish on a conversation that is no longer shown.
    var canSwitch: Bool {
        status != .loading && !isAnswering && !isRunningProcedure && !isUndoing && !isCompacting
    }

    /// Whether 新しい会話 works now: as `canSwitch`, and not before the model is ready.
    var canStartOver: Bool {
        canSwitch && status == .ready
    }

    /// Whether there is something for 停止 to stop: an answer, a procedure or the handover.
    var canStop: Bool {
        isAnswering || isRunningProcedure || isCompacting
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
        } catch AgentError.modelNotReady {
            status = .needsModel
        } catch {
            status = .failed("\(error)")
        }
    }

    /// Starts over in a new conversation; the old one stays in the list.
    func newConversation() async {
        guard canStartOver else { return }
        conversations.startNew()
        await show(conversations.current)
    }

    /// Shows another conversation and starts it from its history.
    func open(_ id: UUID) async {
        guard canSwitch, id != conversations.currentID, let record = conversations.record(id) else { return }
        conversations.open(id)
        await show(record)
    }

    /// Removes a conversation; when it was the one shown, the one used last is shown.
    func delete(_ id: UUID) async {
        guard canSwitch else { return }
        let wasCurrent = id == conversations.currentID
        conversations.remove(id)
        if wasCurrent { await show(conversations.current) }
    }

    private func show(_ record: ConversationRecord) async {
        conversation = nil
        conversations.session = nil
        transcript = record.transcript
        contextTokens = record.contextTokens
        notesForNextMessage = []
        await begin()
    }

    /// Puts an address ("@web", "/weather") and a space in front of the input, once.
    func insertAddress(_ address: String) {
        let prefix = address + " "
        guard !input.hasPrefix(prefix) else { return }
        input = prefix + input
    }

    /// Return and the send button: "/name" alone starts that procedure with its defaults (the input
    /// is cleared once the run has started); anything else is a message for the model. Returns the
    /// task of what it started, so tests can wait for it.
    @discardableResult
    func submit(procedures definitions: [ProcedureDefinition]) -> Task<Void, Never>? {
        guard let procedure = SlashProcedure.parse(input, procedures: definitions) else { return send() }
        let run = runProcedure(procedure, inputs: [:])
        if run != nil { input = "" }
        return run
    }

    /// Returns the task that runs the answer, so tests can wait for it.
    @discardableResult
    func send() -> Task<Void, Never>? {
        guard canSend, let conversation else { return nil }
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        input = ""
        transcript.addUserMessage(text)
        let message = notesForNextMessage.map { $0 + "\n" }.joined() + text
        notesForNextMessage = []
        isAnswering = true
        let task = Task {
            // Pieces of text are shown in batches: every piece redrawn on its own kept the main
            // thread busy laying out the whole growing message (measured on a long code answer).
            var pending = ""
            var shown = ContinuousClock.now
            var failure: (any Error)?
            do {
                for try await event in conversation.send(message) {
                    if case .reading(let done, let total) = event {
                        reading = ReadingProgress.after(done: done, of: total)
                        continue
                    }
                    reading = nil
                    if case .text(let piece) = event {
                        pending += piece
                        guard ContinuousClock.now - shown >= Self.redrawInterval else { continue }
                    } else if case .finished(let stats) = event {
                        contextTokens = stats.contextTokens
                    }
                    if !pending.isEmpty {
                        transcript.apply(.text(pending))
                        pending = ""
                        shown = .now
                    }
                    if case .text = event { continue }
                    transcript.apply(event)
                    if case .toolFinished(let call, _, _) = event, let undoer, await undoer.canUndo(callID: call.id) {
                        transcript.markUndoable(call.id)
                    }
                }
            } catch {
                failure = error
            }
            // However the answer ended (a stopped stream just ends): the text since the last batch.
            if !pending.isEmpty { transcript.apply(.text(pending)) }
            if let failure, !Task.isCancelled {
                transcript.addNotice("エラー: \(failure)", isError: true)
            }
            if Task.isCancelled {
                transcript.stopRunningTools()
                transcript.addNotice("止めました")
            }
            reading = nil
            await save(history: conversation.history())
            isAnswering = false
            answering = nil
            compactIfNeeded()
        }
        answering = task
        return task
    }

    /// Carries out a procedure the person started (the ライブラリ window's 実行, or "/name" alone in
    /// the composer): its card follows the steps, the model hears what it made with the next
    /// message, and the record keeps the card. The runner's tools record their changes under the
    /// card's id (ToolCallContext, as a tool's are under its row's), so the card offers 元に戻す like a
    /// tool row, also after a run that wrote its file and then failed or was stopped. Not while
    /// the model is answering or the files may be in use: a notice says so. Not before the model
    /// is ready either; the screen shows why then. Returns the task, so tests can wait for it; nil
    /// when the run could not start.
    @discardableResult
    func runProcedure(_ definition: ProcedureDefinition, inputs: [String: String]) -> Task<Void, Never>? {
        // Silent while an answer streams: a notice would split its bubble (send() is silent too).
        guard let procedures, status == .ready, let conversation, !isAnswering else { return nil }
        guard !isCompacting, !isUndoing, !isRunningProcedure else {
            transcript.addNotice("整理・元に戻す・別の定型処理の途中では定型処理を始められません")
            return nil
        }
        let id = transcript.startProcedure(name: definition.name, steps: definition.steps.map { (title: $0.title, detail: $0.detail) })
        isRunningProcedure = true
        let task = Task {
            do {
                try await ToolCallContext.$callID.withValue(id) {
                    for try await event in procedures.run(definition.name, inputs: inputs) {
                        transcript.apply(event)
                        if case .finished(let result) = event {
                            notesForNextMessage.append("［定型処理「\(definition.name)」を実行しました: \(result.summary)］")
                        }
                    }
                }
                if Task.isCancelled { transcript.stopProcedure() }
            } catch where Task.isCancelled || error is CancellationError {
                transcript.stopProcedure()
            } catch {
                transcript.failProcedure("\(error)")
            }
            // Whatever the end: a run that wrote its file and then failed 検査する left the file.
            if let undoer, await undoer.canUndo(callID: id) {
                transcript.markUndoable(id)
            }
            await save(history: conversation.history())
            isRunningProcedure = false
            running = nil
        }
        running = task
        return task
    }

    /// Keeps the record up to date with what is on screen and what the model saw.
    private func save(history: [HistoryEntry]) {
        var record = conversations.current
        record.transcript = transcript
        record.history = history
        record.contextTokens = contextTokens
        conversations.update(record)
    }

    /// Past the limit, the conversation is handed over to a new one that starts from its summary;
    /// the screen keeps every message. Stopped or failed, it goes on as it was (the next answer
    /// brings the handover up again).
    private func compactIfNeeded() {
        guard let handover, let conversation, handover.isDue(contextTokens) else { return }
        handover.start(conversation, record: conversations.current) { result in
            switch result {
            case .success(let record):
                self.conversations.update(record)
                await self.show(record)
            case .failure(is CancellationError):
                self.transcript.addNotice("整理を止めました")
            case .failure(let error):
                self.transcript.addNotice("会話を整理できませんでした: \(error)", isError: true)
            }
        }
    }

    /// Stops the answer being written, and with it a tool that is running (a page that is loading),
    /// the procedure being carried out, or the handover being made.
    func stop() {
        answering?.cancel()
        running?.cancel()
        handover?.stop()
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
                let what = if case .procedure = row.kind { "定型処理「\(row.text)」" } else { [row.text, row.detail].compactMap { $0 }.joined(separator: " ") }
                notesForNextMessage.append("［ユーザーが元に戻した操作: \(what)］")
            } catch {
                transcript.addNotice("元に戻せませんでした: \(error)", isError: true)
            }
            if let conversation { await save(history: conversation.history()) }
            isUndoing = false
        }
    }
}
