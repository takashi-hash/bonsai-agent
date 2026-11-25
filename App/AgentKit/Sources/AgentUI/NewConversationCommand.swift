public import SwiftUI

/// The File menu's 新しい会話 (⌘N), in place of the window group's "New Window": it acts on the
/// chat window that has focus and is disabled while that window cannot start over, so ⌘N never
/// opens a second window (the browser, the approvals and the working folders exist once).
public struct NewConversationCommand: View {
    @FocusedValue(\.newConversation) private var newConversation

    public init() {}

    public var body: some View {
        Button("新しい会話") { newConversation?() }
            .keyboardShortcut("n")
            .disabled(newConversation == nil)
    }
}
