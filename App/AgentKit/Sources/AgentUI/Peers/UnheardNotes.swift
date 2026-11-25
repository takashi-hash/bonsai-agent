import AgentCore
import Foundation
import ToolKit

/// What the model has not heard yet of a request sent to another Mac, as notes for the front of the
/// person's next message in that conversation: its notes in their order (AskingNote.inOrder), past
/// those it heard. The session keeps how many were told (`told`), so it holds across switching
/// conversations and restarting the app. A request the agent sent starts past the first (it knows
/// it asked), one whose ending came back as ask_agent's result was told then, and one that ends too
/// late for that is told with the Mac named as the agent asked it (its handle).
enum UnheardNotes {
    /// The notes the model has not heard yet for `session`, which is then marked as heard.
    /// - shown: how the model reads a received file's path (OutgoingRequests has the app's rule).
    static func take(from session: inout AskingSession, shown: (URL) -> String) -> [String] {
        let notes = AskingNote.inOrder(to: session.handle ?? session.peerName, task: session.task, ending: ending(of: session, shown: shown))
        guard notes.count > session.told.rawValue, let told = AskingSession.Told(rawValue: notes.count) else { return [] }
        let unheard = Array(notes.dropFirst(session.told.rawValue))
        session.told = told
        return unheard
    }

    /// How the session ended, as the notes tell it; nil while it goes on.
    private static func ending(of session: AskingSession, shown: (URL) -> String) -> AskingNote.Ending? {
        guard case .ended(let ending) = session.state else { return nil }
        return switch ending {
        case .result(let text, let files): .result(reply: text, files: files.map(shown))
        case .failure(let reason): .failure(MacAnswer.Failure(reason))
        }
    }
}
