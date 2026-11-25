import Foundation
import PeerLink

/// The session of a request from another Mac that this Mac answers, kept in its request
/// conversation's record so it outlives the app (RequestServer): which Mac, which session, how far
/// it has come, and the last message this side sent in it, which goes again on every connection
/// until the other side has it. The requests this Mac asks keep theirs as AskingSession.
struct PeerSession: Codable, Equatable, Sendable {
    enum State: Codable, Equatable, Sendable {
        /// The request is being run.
        case running
        /// The run answered; the return card waits for the person.
        case confirming(PeerReply)
        /// The answer (a result or a failure) is `outgoing`, sent until the other side acks it.
        case delivering
        /// The other side acked the answer: nothing more goes either way.
        case closed
    }

    /// A message to send again, with the files that go with it (a result's, or a request's on the
    /// asking side).
    struct Outgoing: Codable, Equatable, Sendable {
        let message: PeerMessage
        let files: [URL]
    }

    /// The other Mac's device id (what identifies it) and the name it gave when pairing (shown only).
    let peerID: String
    let peerName: String
    /// The session's id, picked by the asking side (A2A's contextId).
    let id: UUID
    /// The request's message id: after a restart the session is opened again with it (SessionBook),
    /// so a copy the asking side sends again is known as one.
    let requestID: UUID
    var state: State
    /// The last message this side sent in the session: sent again, with the same id, on every
    /// connection from the other Mac (it knows copies), until the session closes.
    var outgoing: Outgoing?

    /// Running, or waiting for the person's answer on the return card: what the limit of requests
    /// per Mac counts, and why the conversation cannot be removed yet.
    var isUnderWay: Bool {
        switch state {
        case .running, .confirming: true
        case .delivering, .closed: false
        }
    }

    /// What the return card shows while it waits.
    var reply: PeerReply? {
        if case .confirming(let reply) = state { reply } else { nil }
    }
}
