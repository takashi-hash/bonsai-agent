public import Foundation

/// A conversation's saved computation: the file its KV cache was written to at the end of an
/// earlier run (see Conversation.saveCache), and which conversation it belongs to. Starting from
/// it, only the new message is read; without it, the history is read again.
public struct SavedCache: Sendable, Equatable {
    public let file: URL
    /// The id of the conversation, as the file's metadata records it.
    public let conversation: String

    public init(file: URL, conversation: String) {
        self.file = file
        self.conversation = conversation
    }
}
