import AgentCore
public import Foundation
import Observation
import PeerLink
public import ToolKit

/// The requests from other Macs that this Mac answers, each a conversation of its own
/// (ConversationList): opens one for each request let in, runs it (RequestRunner) with its events
/// in the transcript, keeps the return card's time, and applies what happens to it (RequestEvent),
/// handing each new message for the other Mac to `outgoing` (RequestServer sends it). An answer goes
/// back through the return card, or at once when the person chose that for the Mac (Settings). What
/// the person does in the request's view (送る, 送らない or 止めて断る, 元に戻す) comes here. At launch
/// it picks up what the last run left: a run that was cut off fails, a waiting return card gets
/// the time it had left.
@MainActor
@Observable
public final class IncomingRequests {
    /// How long the return card waits for the person (seconds) before the request ends as `timedOut`.
    public static let replyTimeout: TimeInterval = 30 * 60

    /// Where a session's new message goes, to be sent to its Mac.
    @ObservationIgnored var outgoing: @MainActor (PeerSession) -> Void = { _ in }

    @ObservationIgnored private let conversations: ConversationList
    @ObservationIgnored private let runner: RequestRunner
    @ObservationIgnored private let changes: any ChangeUndoing & ChangeListing
    /// The paired Macs as they are now, with what the person chose for each.
    @ObservationIgnored private let peers: @MainActor () -> [PairedPeer]
    @ObservationIgnored private let timeout: TimeInterval
    /// The runs under way, by request conversation.
    private var runs: [UUID: Task<Void, Never>] = [:]
    /// How a run that is being stopped ends: the person refused, or the other Mac canceled.
    @ObservationIgnored private var stops: [UUID: RequestEvent] = [:]
    /// The return cards' time limits, by request conversation.
    @ObservationIgnored private var deadlines: [UUID: Task<Void, Never>] = [:]

    /// - peers: the paired Macs (PeerService), read when a run answers.
    /// - timeout: how long the return card waits (seconds); shorter in tests.
    public init(
        conversations: ConversationList, runner: RequestRunner, changes: any ChangeUndoing & ChangeListing,
        peers: @escaping @MainActor () -> [PairedPeer], timeout: TimeInterval = IncomingRequests.replyTimeout
    ) {
        self.conversations = conversations
        self.runner = runner
        self.changes = changes
        self.peers = peers
        self.timeout = timeout
        recover()
    }

    /// A request is being run: the app's data must not be erased under it.
    public var isRunning: Bool {
        !runs.isEmpty
    }

    /// The sessions of the requests from the Mac `deviceID`, closed ones too.
    func sessions(from deviceID: String) -> [PeerSession] {
        conversations.records.compactMap { $0.isRequest && $0.peer?.peerID == deviceID ? $0.peer : nil }
    }

    /// How many of that Mac's requests are running or waiting for the person.
    func underWay(from deviceID: String) -> Int {
        sessions(from: deviceID).filter(\.isUnderWay).count
    }

    /// Opens the request's conversation and runs it.
    /// - files: the attached files as the model reads their paths.
    /// - folder: the request's own folder, where its files came (`received/<short id>/`).
    /// - request: the request's message id.
    func open(_ text: String, files: [String], folder: URL, request: UUID, session: UUID, from peer: PairedPeer) {
        var transcript = ChatTranscript()
        let callID = transcript.addRequest(text, from: peer.name, files: files)
        let record = ConversationRecord(
            transcript: transcript,
            peer: PeerSession(
                peerID: peer.deviceID, peerName: peer.name, id: session, requestID: request, state: .running))
        conversations.add(record)
        run(record.id, message: RequestNote.message(from: peer.name, text: text, files: files), callID: callID, folder: folder)
    }

    func cancel(_ session: UUID, from deviceID: String) {
        guard let id = conversation(of: session, from: deviceID) else { return }
        stop(id, .canceled)
    }

    func acknowledge(_ message: UUID, in session: UUID, from deviceID: String) {
        guard let id = conversation(of: session, from: deviceID) else { return }
        apply(.acked(message), to: id)
    }

    /// 送る on the return card.
    func send(_ id: UUID) {
        apply(.sent, to: id)
    }

    /// 送らない on the return card, or 止めて断る while the request runs.
    func decline(_ id: UUID) {
        stop(id, .declined)
    }

    /// 元に戻す on the request's row (`callID`): takes back what the run changed; a waiting return
    /// card then lists the files as they are left. Not while the run goes on. Returns the task, so
    /// tests can wait for it.
    @discardableResult
    func undo(_ callID: UUID, in id: UUID) -> Task<Void, Never>? {
        guard let session = conversations.record(id)?.peer, session.state != .running else { return nil }
        return Task {
            do {
                try await changes.undo(callID: callID)
                let files = await changes.files(changedBy: callID)
                change(id) { record in
                    record.transcript.markUndone(callID)
                    guard var reply = record.peer?.reply else { return }
                    reply.files = files
                    record.peer?.state = .confirming(reply)
                }
            } catch {
                change(id) { $0.transcript.addNotice("元に戻せませんでした: \(error)", isError: true) }
            }
        }
    }

    private func run(_ id: UUID, message: String, callID: UUID, folder: URL) {
        runs[id] = Task {
            // Text is kept until the next event that changes the rows, so the record is not
            // written for every piece of it.
            var text = ""
            func flush(_ record: inout ConversationRecord) {
                if !text.isEmpty { record.transcript.apply(.text(text)) }
                text = ""
            }
            do {
                try await runner.run(
                    message, conversation: id, callID: callID, folder: folder, progress: { apply(.progressed($0), to: id) }
                ) { event in
                    if case .text(let piece) = event {
                        text += piece
                        return
                    }
                    change(id) { record in
                        flush(&record)
                        record.transcript.apply(event)
                    }
                }
                change(id) { flush(&$0) }
                let files = await changes.files(changedBy: callID)
                try Task.checkCancellation()
                let answer = conversations.record(id)?.transcript.answer ?? ""
                apply(.answered(PeerReply(text: answer, files: files, shownAt: Date()), returning: returning(id, folder: folder)), to: id)
                if conversations.record(id)?.peer?.reply != nil { expire(id, after: timeout) }
            } catch {
                change(id) { record in
                    flush(&record)
                    record.transcript.stopRunningTools()
                }
                apply(stops.removeValue(forKey: id) ?? .failed(notice: "エラー: \(error)"), to: id)
            }
            if await changes.canUndo(callID: callID) { change(id) { $0.transcript.markUndoable(callID) } }
            runs[id] = nil
        }
    }

    /// How request `id`'s answer goes back: at once when the person chose that for its Mac, looked up
    /// as the run answers (a return card already shown stays when the choice changes), through the
    /// return card otherwise.
    private func returning(_ id: UUID, folder: URL) -> RequestEvent.Return {
        let deviceID = conversations.record(id)?.peer?.peerID
        let atOnce = peers().contains { $0.deviceID == deviceID && $0.returnsWithoutConfirmation }
        return atOnce ? .atOnce(ownFolder: folder) : .afterConfirmation
    }

    /// A run under way is stopped first and ends with `event`; otherwise the event applies now.
    private func stop(_ id: UUID, _ event: RequestEvent) {
        guard conversations.record(id)?.peer?.state == .running, let run = runs[id] else { return apply(event, to: id) }
        stops[id] = event
        run.cancel()
    }

    private func expire(_ id: UUID, after seconds: TimeInterval) {
        deadlines[id] = Task {
            try? await Task.sleep(for: .seconds(max(0, seconds)))
            guard !Task.isCancelled else { return }
            apply(.timedOut, to: id)
        }
    }

    /// At launch: what the sessions left by the last run need.
    private func recover() {
        for record in conversations.records where record.isRequest {
            switch record.peer?.state {
            case .running?:
                apply(.failed(notice: "アプリが終わったため、依頼を最後まで実行できませんでした"), to: record.id)
            case .confirming(let reply)?:
                expire(record.id, after: reply.shownAt.addingTimeInterval(timeout).timeIntervalSinceNow)
            case .delivering?, .closed?, nil:
                break
            }
        }
    }

    /// Applies the event; a new message for the other Mac goes to `outgoing`, and a return card
    /// that is answered no longer has a time limit.
    private func apply(_ event: RequestEvent, to id: UUID) {
        guard var record = conversations.record(id) else { return }
        let before = record.peer?.outgoing
        guard event.apply(to: &record), let session = record.peer else { return }
        conversations.update(record)
        if session.reply == nil { deadlines.removeValue(forKey: id)?.cancel() }
        if session.outgoing != before, session.outgoing != nil { outgoing(session) }
    }

    private func conversation(of session: UUID, from deviceID: String) -> UUID? {
        conversations.records.first { $0.isRequest && $0.peer?.peerID == deviceID && $0.peer?.id == session }?.id
    }

    /// Changes a request conversation's record, and saves it when anything changed.
    private func change(_ id: UUID, _ edit: (inout ConversationRecord) -> Void) {
        guard var record = conversations.record(id) else { return }
        let before = record
        edit(&record)
        if record != before { conversations.update(record) }
    }
}
