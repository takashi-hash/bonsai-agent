import Foundation
import Synchronization

/// The sessions this Mac shares with each paired Mac, and the messages already kept in each. A
/// session is the A2A context: the asking side picks its id at random and opens it by sending the
/// request; the answering side opens it by keeping that request. Any other message must name a
/// session open with the same Mac, so the other side can neither start a second request in a
/// session nor reach a session it does not share. Which conversation a session belongs to is the
/// caller's to keep; after a restart it opens its sessions again (`open`).
public final class SessionBook: Sendable {
    enum Verdict: Equatable {
        case new
        /// Already kept (the other side resent it): a copy, to ack again at most.
        case duplicate
    }

    private struct Key: Hashable {
        let deviceID: String
        let session: UUID
    }

    private let sessions = Mutex<[Key: RecentIDs]>([:])

    public init() {}

    /// Opens `session` with `peer`: for a request this Mac sends, or one it kept before a restart,
    /// with the ids of the messages it kept in it then (the request's on the answering side, the
    /// ending's on the asking side), so a copy the other side sends again is known as one instead of
    /// taken for a second request or a second answer.
    public func open(_ session: UUID, with peer: PairedPeer, kept: [UUID] = []) {
        let key = Key(deviceID: peer.deviceID, session: session)
        sessions.withLock { sessions in
            var ids = sessions[key] ?? RecentIDs()
            for id in kept { ids.insert(id) }
            sessions[key] = ids
        }
    }

    /// Judges a message that arrived from `peer` in `session`.
    func admit(_ message: PeerMessage, in session: UUID, from peer: PairedPeer) throws -> Verdict {
        try sessions.withLock { sessions in
            let isRequest = if case .request = message.body { true } else { false }
            guard let kept = sessions[Key(deviceID: peer.deviceID, session: session)] else {
                if isRequest { return .new }
                throw PeerLinkError.unknownSession
            }
            if kept.contains(message.id) { return .duplicate }
            if isRequest { throw PeerLinkError.sessionInUse }
            return .new
        }
    }

    /// Records that a message (and its files) was kept; a request opens its session here.
    func keep(_ id: UUID, in session: UUID, from peer: PairedPeer) {
        sessions.withLock { $0[Key(deviceID: peer.deviceID, session: session), default: RecentIDs()].insert(id) }
    }

    /// The last ids kept in a session, at most PeerLimits.rememberedMessages.
    private struct RecentIDs {
        private var order: [UUID] = []
        private var members: Set<UUID> = []

        func contains(_ id: UUID) -> Bool { members.contains(id) }

        mutating func insert(_ id: UUID) {
            guard members.insert(id).inserted else { return }
            order.append(id)
            if order.count > PeerLimits.rememberedMessages { members.remove(order.removeFirst()) }
        }
    }
}
