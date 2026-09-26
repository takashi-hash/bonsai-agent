import SwiftUI

/// Text can be selected once it has stopped changing. While an answer streams, selectable text
/// costs a fresh text layout of the whole message at every piece (SwiftUI's selection support
/// rebuilds its layout manager): measured, that was the largest share of the main thread's time
/// during a long answer, and the screen stuttered.
struct SelectableWhenSettled: ViewModifier {
    let isStreaming: Bool

    func body(content: Content) -> some View {
        if isStreaming {
            content
        } else {
            content.textSelection(.enabled)
        }
    }
}
