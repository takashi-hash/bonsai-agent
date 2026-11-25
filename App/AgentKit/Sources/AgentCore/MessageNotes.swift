/// How the app's notes for the model (a request to another Mac and how it ended, AskingNote; a
/// procedure that ran; an undone change) go with the person's next message: each on a line of its
/// own, in front of the person's text. Here, below the screen and the evals, so the chat (ChatModel)
/// and the evals (ScenarioRunner) send the model the same message.
public enum MessageNotes {
    public static func message(_ text: String, after notes: [String]) -> String {
        notes.map { $0 + "\n" }.joined() + text
    }
}
