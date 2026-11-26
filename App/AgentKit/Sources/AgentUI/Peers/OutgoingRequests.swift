import Foundation
import PeerLink

/// The requests this Mac sent the paired Macs, each kept in the conversation it was asked from
/// (ConversationRecord.asked, ConversationList): starts one (the person's, or the agent's), applies
/// what happens to it (AskingEvent), and says what the model has not heard of them yet
/// (UnheardNotes). A new message for the other Mac (a request, a cancel) goes to `deliver`
/// (RequestClient, which makes this, sends it and keeps a connection to each Mac with open
/// requests); a session that is over goes to `onEnded` (AgentAsking, whose answer may wait for it).
/// The conversation's own record is changed only here, in the sessions and the peer mode; the chat
/// keeps the transcript, where each request has its card. When a conversation is removed, its
/// requests that may still be answered are kept as forgotten sessions until their answer has been
/// acked.
@MainActor
public final class OutgoingRequests {
    /// Told when a session is over, with its ending, or with none when its conversation was removed
    /// first. Only AgentAsking waits for endings, and only of the sessions it sent, so none is
    /// missed before it sets this.
    var onEnded: @MainActor (UUID, AskingSession.Ending?) -> Void = { _, _ in }
    /// The sessions of removed conversations that may still be answered.
    let forgotten: ForgottenSessions

    private let conversations: ConversationList
    private let shown: @MainActor (URL) -> String
    private let deliver: @MainActor (AskingSession) -> Void

    /// - shown: how the model reads the path of a file that came back. The app gives the tools' own
    ///   rule, so the notes name a received file as ask_agent's result does (the screen knows
    ///   nothing of paths, as with FileAttachments).
    /// - deliver: where a session's new message goes, to be sent to its Mac.
    init(
        conversations: ConversationList, forgotten: ForgottenSessions = ForgottenSessions(), shown: @escaping @MainActor (URL) -> String,
        deliver: @escaping @MainActor (AskingSession) -> Void
    ) {
        self.conversations = conversations
        self.forgotten = forgotten
        self.shown = shown
        self.deliver = deliver
    }

    /// Session `id` as its conversation's record keeps it now.
    func session(_ id: UUID) -> AskingSession? {
        record(holding: id)?.asked.first { $0.id == id }
    }

    /// Every session asked of the Mac `deviceID`, ended ones too.
    func sessions(with deviceID: String) -> [AskingSession] {
        sessions.filter { $0.peerID == deviceID }
    }

    /// Before a conversation is removed: its requests are canceled (a cancel goes now, if the
    /// other Mac is connected and has heard of the request), and those whose answer has not come
    /// are kept as forgotten sessions.
    func forget(_ record: ConversationRecord) {
        var record = record
        for session in record.asked where session.isOpen {
            _ = AskingEvent.canceled.apply(to: &record, session: session.id, at: Date())
            onEnded(session.id, nil)
        }
        for session in record.asked where session.endingID == nil {
            forgotten.keep(session)
            if session.outgoing != nil { deliver(session) }
        }
    }

    /// The Macs that have requests waiting for them.
    var waitingPeers: Set<String> {
        Set(sessions.filter(\.isOpen).map(\.peerID))
    }

    func hasOpen(with deviceID: String) -> Bool {
        sessions(with: deviceID).contains(where: \.isOpen)
    }

    /// Starts a request in conversation `conversation`, in a new session.
    /// - task: what the person (or the agent) asked, as written (the card and the model's note show it).
    /// - text: what the other Mac gets: the task with the attached files' paths as their names.
    /// - agentHandle: when the agent sent it (ask_agent), how it named the Mac: the model is never
    ///   told that it was sent, and a late note on its ending names the Mac so.
    func ask(
        _ task: String, sending text: String, files: [URL], to peer: PairedPeer, in conversation: UUID, agentHandle: String? = nil
    ) -> AskingSession {
        let byAgent = agentHandle != nil
        let session = AskingSession(
            peerID: peer.deviceID, peerName: peer.name, id: UUID(), task: task, sentAt: Date(), state: .sending,
            outgoing: PendingMessage(message: PeerMessage(.request(text: text)), files: files), told: byAgent ? .request : .nothing,
            byAgent: byAgent, handle: agentHandle, sentFiles: files.isEmpty ? nil : files.map(\.lastPathComponent))
        guard var record = conversations.record(conversation) else { return session }
        record.asked.append(session)
        conversations.update(record)
        deliver(session)
        return session
    }

    /// Whether requests may be sent from conversation `conversation`: one of the person's own, not
    /// one that answers another Mac's request (requests do not chain).
    func canAsk(from conversation: UUID) -> Bool {
        conversations.record(conversation).map { !$0.isRequest } ?? false
    }

    /// The model heard how session `id` ended (ask_agent's result): no note tells it again.
    func heard(_ id: UUID) {
        guard var record = record(holding: id), let index = record.asked.firstIndex(where: { $0.id == id }) else { return }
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
        let wasOpen = record(holding: session, from: deviceID)?.asked.first { $0.id == session }?.isOpen == true
        apply(.ended(ending, id: id), to: session, from: deviceID)
        return wasOpen
    }

    /// What the model has not heard yet of the requests in conversation `conversation`, as notes
    /// for the front of the person's next message; they count as heard from now on.
    func notes(for conversation: UUID) -> [String] {
        guard var record = conversations.record(conversation) else { return [] }
        let notes = record.asked.indices.flatMap { UnheardNotes.take(from: &record.asked[$0], shown: shown) }
        if !notes.isEmpty { conversations.update(record) }
        return notes
    }

    /// Every session of every conversation, ended ones too.
    private var sessions: [AskingSession] {
        conversations.records.flatMap(\.asked)
    }

    /// The record of the conversation that asked session `id` (of the Mac `deviceID`, when given).
    private func record(holding id: UUID, from deviceID: String? = nil) -> ConversationRecord? {
        conversations.records.first { record in
            record.asked.contains { $0.id == id && (deviceID == nil || $0.peerID == deviceID) }
        }
    }

    /// Applies the event to the session (one from the other Mac only when it is that Mac's); a new
    /// message for the other Mac goes to `deliver`, and an ending to `onEnded`.
    private func apply(_ event: AskingEvent, to id: UUID, from deviceID: String? = nil) {
        guard var record = record(holding: id, from: deviceID), let before = record.asked.first(where: { $0.id == id }),
            event.apply(to: &record, session: id, at: Date()), let after = record.asked.first(where: { $0.id == id })
        else { return }
        conversations.update(record)
        if after.outgoing != before.outgoing, after.outgoing != nil { deliver(after) }
        if before.isOpen, case .ended(let ending) = after.state { onEnded(id, ending) }
    }
}
