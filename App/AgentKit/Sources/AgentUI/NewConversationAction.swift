import SwiftUI

/// What the chat window offers the File menu's 新しい会話: the action to start over, or nil while
/// an answer is being written or the model is not ready, which disables the command (and ⌘N).
struct NewConversationAction: FocusedValueKey {
    typealias Value = () -> Void
}

extension FocusedValues {
    var newConversation: NewConversationAction.Value? {
        get { self[NewConversationAction.self] }
        set { self[NewConversationAction.self] = newValue }
    }
}
