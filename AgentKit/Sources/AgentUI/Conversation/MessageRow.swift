import SwiftUI

/// One message, shown by its kind.
struct MessageRow: View {
    let message: ChatTranscript.Message
    /// The answer is still being written into this message.
    let isStreaming: Bool
    let canUndo: Bool
    let onUndo: () -> Void

    var body: some View {
        switch message.kind {
        case .user:
            UserMessageView(text: message.text)
        case .assistant:
            AssistantMessageView(text: message.text, detail: message.detail, isStreaming: isStreaming)
        case .tool(let running):
            ToolCallRow(message: message, isRunning: running, canUndo: canUndo, onUndo: onUndo)
        case .notice(let isError):
            NoticeRow(text: message.text, isError: isError)
        case .procedure(let progress):
            ProcedureRow(progress: progress, undo: message.undo, canUndo: canUndo, onUndo: onUndo)
        }
    }
}
