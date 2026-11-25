import Foundation
import PeerLink

/// The requests this Mac sent the paired Macs, each kept in the conversation it was asked from
/// (ConversationRecord.asked, ConversationList): starts one (the person's, or the agent's), applies
/// what happens to it (AskingEvent), hands its ending to whoever waits for it (the agent's
/// ask_agent, AgentAsking), and says what the model has not heard of them yet (UnheardNotes). A new
/// message for the other Mac (a request, a cancel) goes to `outgoing`: RequestClient sends it, and
/// keeps a connection to each Mac with open requests. The conversation's own record is changed only
/// here, in the sessions and the peer mode; the chat keeps the transcript, where each request has
/// its card. When a conversation is removed, its requests that may still be answered are kept as
/// forgotten sessions (saved by the app through `onForgottenChange`) until their answer has been acked.
@MainActor
public final class OutgoingRequests {
    /// Where a session's new message goes, to be sent to its Mac.
    var outgoing: @MainActor (AskingSession) -> Void = { _ in }
    /// The sessions of removed conversations that may still be answered.
    private(set) var forgotten: [ForgottenSession] {
        didSet { onForgottenChange(forgotten) }
    }

    private let conversations: ConversationList
    private let onForgottenChange: @MainActor ([ForgottenSession]) -> Void
    /// Where each open session's ending goes once it comes (`ending(of:)`), by session id.
    private var waiting: [UUID: [AsyncStream<AskingSession.Ending>.Continuation]] = [:]

    /// - forgotten: the forgotten sessions the last run left (saved through `onForgottenChange`).
    public init(
        conversations: ConversationList, forgotten: [ForgottenSession] = [],
        onForgottenChange: @escaping @MainActor ([ForgottenSession]) -> Void = { _ in }
    ) {
        self.conversations = conversations
        self.forgotten = forgotten
        self.onForgottenChange = onForgottenChange
    }

    /// Every session asked of the Mac `deviceID`, ended ones too.
    func sessions(with deviceID: String) -> [AskingSession] {
        conversations.records.flatMap(\.asked).filter { $0.peerID == deviceID }
    }

    /// The forgotten sessions with the Mac `deviceID`.
    func forgottenSessions(with deviceID: String) -> [UUID] {
        forgotten.filter { $0.peerID == deviceID }.map(\.id)
    }

    /// Before a conversation is removed: its requests are canceled (a cancel goes now, if the
    /// other Mac is connected and has heard of the request), and those whose answer has not come
    /// are kept as forgotten sessions.
    func forget(_ record: ConversationRecord) {
        var record = record
        for session in record.asked where session.isOpen {
            _ = AskingEvent.canceled.apply(to: &record, session: session.id, at: Date())
            for waiter in waiting.removeValue(forKey: session.id) ?? [] { waiter.finish() }
        }
        for session in record.asked where session.endingID == nil {
            forgotten.append(ForgottenSession(peerID: session.peerID, id: session.id))
            if session.outgoing != nil { outgoing(session) }
        }
    }

    /// The other Mac's answer in a session was acked: a forgotten session needs nothing more.
    func acked(_ session: UUID, from deviceID: String) {
        forgotten.removeAll { $0.id == session && $0.peerID == deviceID }
    }

    /// The Macs that have requests waiting for them.
    var waitingPeers: Set<String> {
        Set(conversations.records.flatMap(\.asked).filter(\.isOpen).map(\.peerID))
    }

    func hasOpen(with deviceID: String) -> Bool {
        sessions(with: deviceID).contains(where: \.isOpen)
    }

    /// Starts a request in conversation `conversation`, in a new session.
    /// - task: what the person (or the agent) asked, as written (the card and the model's note show it).
    /// - text: what the other Mac gets: the task with the attached files' paths as their names.
    /// - byAgent: the agent sent it (ask_agent): the model is never told that it was sent.
    func ask(
        _ task: String, sending text: String, files: [URL], to peer: PairedPeer, in conversation: UUID, byAgent: Bool = false
    ) -> AskingSession {
        let session = AskingSession(
            peerID: peer.deviceID, peerName: peer.name, id: UUID(), task: task, sentAt: Date(), state: .sending,
            outgoing: .init(message: PeerMessage(.request(text: text)), files: files), told: byAgent ? .request : .nothing,
            byAgent: byAgent)
        guard var record = conversations.record(conversation) else { return session }
        record.asked.append(session)
        conversations.update(record)
        outgoing(session)
        return session
    }

    /// Whether requests may be sent from conversation `conversation`: one of the person's own, not
    /// one that answers another Mac's request (requests do not chain).
    func canAsk(from conversation: UUID) -> Bool {
        conversations.record(conversation).map { !$0.isRequest } ?? false
    }

    /// The ending of session `id`: at once when it has ended, otherwise once it does. The stream
    /// finishes without one when the session is not here, or its conversation is removed first.
    func ending(of id: UUID) -> AsyncStream<AskingSession.Ending> {
        let (stream, continuation) = AsyncStream.makeStream(of: AskingSession.Ending.self)
        switch conversations.records.flatMap(\.asked).first(where: { $0.id == id })?.state {
        case .ended(let ending)?:
            continuation.yield(ending)
            continuation.finish()
        case nil:
            continuation.finish()
        case .sending?, .progressing?:
            waiting[id, default: []].append(continuation)
        }
        return stream
    }

    /// The model heard how session `id` ended (ask_agent's result): no note tells it again.
    func heard(_ id: UUID) {
        guard var record = conversations.records.first(where: { $0.asked.contains { $0.id == id } }),
            let index = record.asked.firstIndex(where: { $0.id == id })
        else { return }
        record.asked[index].told = .ending
        conversations.update(record)
    }

    /// 取り消す on the request's card.
    func cancel(_ session: UUID) {
        apply(.canceled, to: session)
    }

    func cancelSent(_ session: UUID) {
        apply(.cancelSent, to: session)
    }

    func progressed(_ session: UUID, to state: PeerMessage.TaskState, from deviceID: String) {
        apply(.progressed(state), to: session, from: deviceID)
    }

    /// The other Mac's ending for a session. Returns whether the session took it, so the files of
    /// one it did not take (it was canceled here, or its conversation removed: forgotten) can go.
    func end(_ session: UUID, with ending: AskingSession.Ending, id: UUID, from deviceID: String) -> Bool {
        let wasOpen = conversations.records.flatMap(\.asked).first { $0.id == session && $0.peerID == deviceID }?.isOpen == true
        apply(.ended(ending, id: id), to: session, from: deviceID)
        return wasOpen
    }

    /// What the model has not heard yet of the requests in conversation `conversation`, as notes
    /// for the front of the person's next message; they count as heard from now on.
    func notes(for conversation: UUID) -> [String] {
        guard var record = conversations.record(conversation) else { return [] }
        let notes = record.asked.indices.flatMap { UnheardNotes.take(from: &record.asked[$0]) }
        if !notes.isEmpty { conversations.update(record) }
        return notes
    }

    /// Applies the event to the session (one from the other Mac only when it is that Mac's); a new
    /// message for the other Mac goes to `outgoing`.
    private func apply(_ event: AskingEvent, to session: UUID, from deviceID: String? = nil) {
        guard
            var record = conversations.records.first(where: { record in
                record.asked.contains { $0.id == session && (deviceID == nil || $0.peerID == deviceID) }
            })
        else { return }
        let before = record.asked.first { $0.id == session }?.outgoing
        guard event.apply(to: &record, session: session, at: Date()), let after = record.asked.first(where: { $0.id == session }) else { return }
        conversations.update(record)
        if after.outgoing != before, after.outgoing != nil { outgoing(after) }
        if case .ended(let ending) = after.state, let waiters = waiting.removeValue(forKey: session) {
            for waiter in waiters {
                waiter.yield(ending)
                waiter.finish()
            }
        }
    }
}
