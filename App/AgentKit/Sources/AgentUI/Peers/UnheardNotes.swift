import AgentCore
import PeerLink
import ToolKit

/// What the model has not heard yet of a request sent to another Mac, as notes for the front of the
/// person's next message in that conversation (AskingNote has the wording): that it was sent, then
/// how it ended, each once. The session keeps how much was told (`told`), so it holds across
/// switching conversations and restarting the app. A request the agent sent starts past the first
/// (it knows it asked), and one whose ending came back as ask_agent's result was told then.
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
            AskingNote.failure(of: session.peerName, reason: MacAnswer.Failure(reason))
        }
    }
}
