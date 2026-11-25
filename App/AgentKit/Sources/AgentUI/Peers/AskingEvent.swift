import Foundation
import PeerLink

/// What happens to a request on the asking Mac, and, in one table, what each event does to its
/// session in the conversation's record: the next state, what goes to the other Mac (kept as
/// `outgoing`), and whether the conversation turns to peer mode. The ack of an ending is not here:
/// it goes for every ending that arrives, copies too (RequestClient).
enum AskingEvent: Equatable, Sendable {
    /// The other Mac says where the request stands.
    case progressed(PeerMessage.TaskState)
    /// The other Mac ended it, with this message: a result with its saved files, or a failure.
    case ended(AskingSession.Ending, id: UUID)
    /// The person canceled it on its card.
    case canceled
    /// The cancel went out.
    case cancelSent

    /// Applies the event to session `id` of the record, at `now`. Returns false, changing nothing,
    /// when it does not apply in the session's state (an ending after the person canceled is only
    /// noted, so a copy of it is acked again; its files are not kept).
    func apply(to record: inout ConversationRecord, session id: UUID, at now: Date) -> Bool {
        guard let index = record.asked.firstIndex(where: { $0.id == id }) else { return false }
        var session = record.asked[index]
        func end(_ ending: AskingSession.Ending, sending: PeerMessage.Body? = nil) {
            session.state = .ended(ending)
            session.outgoing = sending.map { .init(message: PeerMessage($0), files: []) }
            session.endedAt = now
        }
        switch (session.state, self) {
        case (.sending, .progressed(let state)), (.progressing, .progressed(let state)):
            session.state = .progressing(state)
            session.outgoing = nil
        case (.sending, .ended(let ending, let message)), (.progressing, .ended(let ending, let message)):
            end(ending)
            session.endingID = message
            if case .result = ending { record.peerMode = true }
        case (.ended, .ended(_, let message)) where session.endingID == nil:
            session.endingID = message
        case (.sending, .canceled):
            // The other Mac may not have the request: a cancel in a session it does not know would
            // end the connection, so none goes.
            end(.failure(.canceled))
        case (.progressing, .canceled):
            end(.failure(.canceled), sending: .cancel)
        case (.ended, .cancelSent) where session.outgoing?.message.body == .cancel:
            session.outgoing = nil
        default:
            return false
        }
        record.asked[index] = session
        return true
    }
}
