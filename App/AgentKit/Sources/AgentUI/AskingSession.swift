import Foundation
import PeerLink

/// A request this Mac sent another Mac, kept in the record of the conversation it was asked from
/// (ConversationRecord.asked) so it outlives the app: which Mac, which session, who asked (the person
/// or the agent) and what, how far it has come, what came back, and how much of it the model has
/// heard. Its card in the chat (AskedRow) shows it; OutgoingRequests changes it (AskingEvent),
/// RequestClient sends its `outgoing`.
struct AskingSession: Codable, Equatable, Sendable {
    enum State: Codable, Equatable, Sendable {
        /// Nothing heard from the other Mac yet: the request goes on every connection (依頼中).
        case sending
        /// The other Mac has it, waiting its turn for the model (順番待ち) or working on it (作業中).
        case progressing(PeerMessage.TaskState)
        /// It is over: what came back, or that the person canceled it here.
        case ended(Ending)
    }

    enum Ending: Codable, Equatable, Sendable {
        /// The reply the other Mac's person sent, and where its files were saved.
        case result(text: String, files: [URL])
        case failure(PeerMessage.FailureReason)
    }

    /// How much of it the model has heard, in front of the person's next message: how many of its
    /// notes, in their order (AskingNote.inOrder), were told (UnheardNotes).
    enum Told: Int, Codable, Sendable {
        case nothing
        case request
        case ending
    }

    /// The other Mac's device id (what identifies it) and the name it gave when pairing.
    let peerID: String
    let peerName: String
    /// The session's id, picked here at random (A2A's contextId).
    let id: UUID
    /// What the person (or the agent) asked, with this Mac's paths: the card and the model's note show it.
    let task: String
    let sentAt: Date
    var state: State
    /// What goes to the other Mac: the request with its files until it has heard of it, then a
    /// cancel once if the person cancels.
    var outgoing: PendingMessage?
    /// The id of the ending the other Mac sent: after a restart the session is opened with it
    /// (SessionBook), so a copy sent again because the ack was lost is known, and acked again.
    var endingID: UUID?
    var endedAt: Date?
    var told: Told = .nothing
    /// The agent sent it (ask_agent), not the person ("@mac:…"). The model knows it asked, so its
    /// `told` starts past the request; the card says who asked.
    var byAgent = false
    /// How the agent named the Mac when it sent it ("mac:Studio"): the note on how it ended, when
    /// that comes too late for ask_agent's result, names the Mac as the model asked it. Nil for the
    /// person's, and for the agent's from before it was kept.
    var handle: String?
    /// The names of the files that went with the request, for its card: whatever the task named
    /// goes without a card of its own (TaskFiles, PeerAsking), so the card shows what left. Nil when
    /// none went, and for sessions from before it was kept.
    var sentFiles: [String]?

    /// Still waiting for the other Mac: RequestClient keeps a connection to it meanwhile.
    var isOpen: Bool {
        if case .ended = state { false } else { true }
    }
}

extension AskingSession {
    /// Reads sessions saved before `byAgent` existed as the person's.
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        peerID = try container.decode(String.self, forKey: .peerID)
        peerName = try container.decode(String.self, forKey: .peerName)
        id = try container.decode(UUID.self, forKey: .id)
        task = try container.decode(String.self, forKey: .task)
        sentAt = try container.decode(Date.self, forKey: .sentAt)
        state = try container.decode(State.self, forKey: .state)
        outgoing = try container.decodeIfPresent(PendingMessage.self, forKey: .outgoing)
        endingID = try container.decodeIfPresent(UUID.self, forKey: .endingID)
        endedAt = try container.decodeIfPresent(Date.self, forKey: .endedAt)
        told = try container.decode(Told.self, forKey: .told)
        byAgent = try container.decodeIfPresent(Bool.self, forKey: .byAgent) ?? false
        handle = try container.decodeIfPresent(String.self, forKey: .handle)
        sentFiles = try container.decodeIfPresent([String].self, forKey: .sentFiles)
    }
}
