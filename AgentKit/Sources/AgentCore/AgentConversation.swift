public import Foundation

/// Anything that answers user messages as a stream of events. `Conversation` is the model itself;
/// the Agents module wraps it (the working-folder note, "@name" for child agents), and screens and
/// evaluation tests use scripted stand-ins. Streams are made with `AnswerStream`.
public protocol AgentConversation: Sendable {
    func send(_ text: String) -> AsyncThrowingStream<AgentEvent, Error>
    /// What the model has seen so far, to start the conversation again from later.
    func history() async -> [HistoryEntry]
    /// Writes the conversation's computation to `file`, to start again from it without reading
    /// the history (Conversation.saveCache); a stand-in does nothing.
    func saveCache(to file: URL, conversation id: String) async throws
}
