import SwiftUI

/// The request another Mac sent, at the top of its conversation: who sent it, the text as the
/// other person wrote it, the attached files, and 元に戻す once the run changed something (its
/// changes are recorded under this row, as a procedure's are under its card). A neutral panel like
/// the tool rows: it is neither the person's bubble nor the assistant's answer.
struct RequestRow: View {
    let name: String
    let message: ChatTranscript.Message
    let canUndo: Bool
    let onUndo: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: "desktopcomputer").foregroundStyle(.secondary).frame(width: 16)
                Text("\(name) からの依頼").font(.callout.weight(.medium))
                Spacer(minLength: 0)
                UndoControl(undo: message.undo, canUndo: canUndo, onUndo: onUndo)
            }
            Text(message.text).font(MarkdownView.bodyFont).lineSpacing(3).textSelection(.enabled).padding(.leading, 24)
            if let detail = message.detail {
                Text(detail).font(.callout).foregroundStyle(.secondary).textSelection(.enabled).padding(.leading, 24)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.panel, in: .rect(cornerRadius: 12))
        .padding(.leading, 36)
    }
}
