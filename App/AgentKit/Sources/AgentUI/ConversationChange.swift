public import Foundation

/// What changed in the ConversationList, for the app to keep on disk.
public enum ConversationChange: Sendable {
    /// A record was added or updated.
    case saved(ConversationRecord)
    case removed(UUID)
    /// Another record became the current one.
    case opened(UUID)
}
