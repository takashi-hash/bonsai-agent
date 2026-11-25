import AgentCore
import PeerLink

/// What the model has not heard yet of a request the person sent another Mac, as notes for the
/// front of their next message in that conversation (AskingNote has the wording): that it was
/// sent, then how it ended, each once. The session keeps how much was told (`told`), so it holds
/// across switching conversations and restarting the app.
enum UnheardNotes {
    /// The notes the model has not heard yet for `session`, which is then marked as heard.
    static func take(from session: inout AskingSession) -> [String] {
        var notes: [String] = []
        if session.told == .nothing {
            notes.append(AskingNote.request(to: session.peerName, task: session.task))
            session.told = .request
        }
        if case .ended(let ending) = session.state, session.told == .request {
            notes.append(note(for: ending, of: session))
            session.told = .ending
        }
        return notes
    }

    private static func note(for ending: AskingSession.Ending, of session: AskingSession) -> String {
        switch ending {
        case .result(let text, let files):
            AskingNote.result(
                from: session.peerName, reply: text, files: files.map { ReceivedFileWriter.path(of: $0, session: session.id) })
        case .failure(let reason):
            AskingNote.failure(of: session.peerName, reason: Self.reason(reason))
        }
    }

    /// Why a request ended without a result, in the app's fixed words (the other Mac sends only
    /// the reason, never a text of its own). What the model sees.
    private static func reason(_ reason: PeerMessage.FailureReason) -> String {
        switch reason {
        case .declined: "相手が断りました"
        case .timedOut: "相手の確認が時間切れになりました"
        case .canceled: "ユーザーが取り消しました"
        case .failed: "相手の Mac で失敗しました"
        case .busy: "相手の Mac がほかの依頼で手いっぱいでした"
        }
    }
}
