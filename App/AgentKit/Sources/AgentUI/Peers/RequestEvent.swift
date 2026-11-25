import Foundation
import PeerLink
import ToolKit

/// What happens to a request on the answering Mac, and, in one table, what each event does to its
/// conversation: the session's next state, the message that goes back (kept as `outgoing` and sent
/// again until acked) and the line the transcript gets. The rest only says what happened.
enum RequestEvent: Equatable, Sendable {
    /// How a run's answer goes back.
    enum Return: Equatable, Sendable {
        /// Once the person presses 送る on the return card, with every file the run left changed.
        case afterConfirmation
        /// At once, with only the files inside `ownFolder` (the request's `received/<short id>/`):
        /// the person chose this for that Mac in Settings.
        case atOnce(ownFolder: URL)
    }

    /// The run waits for the model, or has it.
    case progressed(PeerMessage.TaskState)
    /// The run answered with `reply`, which goes back as `returning` says.
    case answered(PeerReply, returning: Return)
    /// The run ended with an error. `notice` says what went wrong, here only: the other Mac hears
    /// `failed` and nothing else.
    case failed(notice: String)
    /// The person refused: 送らない on the return card, or 止めて断る while it runs.
    case declined
    /// The other Mac canceled its request.
    case canceled
    /// The return card waited too long.
    case timedOut
    /// 送る on the return card: the reply goes with its files.
    case sent
    /// The other Mac has the message with this id.
    case acked(UUID)

    /// Applies the event to a request conversation. Returns false, changing nothing, when it does
    /// not apply in the session's state (a stop once the answer went, an ack for another message).
    func apply(to record: inout ConversationRecord) -> Bool {
        guard var session = record.peer else { return false }
        let name = session.peerName
        func answer(_ body: PeerMessage.Body, files: [URL] = [], notice: String, isError: Bool = false) {
            session.state = .delivering
            session.outgoing = .init(message: PeerMessage(body), files: files)
            record.transcript.addNotice(notice, isError: isError)
        }
        // A result carries at most PeerLimits.filesPerMessage files, the first ones, so it can always
        // be sent; the notice (given how many go) says how many were left behind.
        func result(_ text: String, files: [URL], notice: (_ going: Int) -> String) {
            let going = Array(files.prefix(PeerLimits.filesPerMessage))
            let left = files.count - going.count
            answer(.result(text: text), files: going, notice: notice(going.count) + (left > 0 ? "（ほか \(left) 件は多すぎて送れませんでした）" : ""))
        }
        switch (session.state, self) {
        case (.running, .progressed(let state)):
            session.outgoing = .init(message: PeerMessage(.progress(state)), files: [])
        case (.running, .answered(let reply, .afterConfirmation)):
            session.state = .confirming(reply)
        case (.running, .answered(let reply, .atOnce(let folder))):
            result(reply.text, files: reply.files.filter { $0.isWithin(folder) }) { going in
                "確認せずに \(name) に送ります" + (going > 0 ? "（添付 \(going) 件）" : "")
            }
        case (.running, .failed(let notice)):
            answer(.failure(.failed), notice: notice, isError: true)
        case (.running, .declined), (.confirming, .declined):
            answer(.failure(.declined), notice: "断りました")
        case (.running, .canceled), (.confirming, .canceled):
            answer(.failure(.canceled), notice: "\(name) が依頼を取り消しました")
        case (.confirming, .timedOut):
            answer(.failure(.timedOut), notice: "時間内に返事がなかったので、送らずに終えました")
        case (.confirming(let reply), .sent):
            result(reply.text, files: reply.files) { _ in "\(name) に送ります" }
        case (.delivering, .acked(let id)) where session.outgoing?.message.id == id:
            session.state = .closed
            session.outgoing = nil
            record.transcript.addNotice("\(name) に届きました")
        default:
            return false
        }
        record.peer = session
        return true
    }
}
