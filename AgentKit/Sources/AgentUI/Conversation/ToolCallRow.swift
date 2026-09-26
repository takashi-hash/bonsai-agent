import SwiftUI

/// A tool call as one compact line: its symbol (a spinner while it runs), what it did, and 元に戻す
/// when it changed something. Lined up with the answer text; a child agent's calls are indented.
struct ToolCallRow: View {
    let message: ChatTranscript.Message
    let isRunning: Bool
    let canUndo: Bool
    let onUndo: () -> Void

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Group {
                if isRunning {
                    ProgressView().controlSize(.mini)
                } else {
                    Image(systemName: message.symbol ?? "questionmark").foregroundStyle(.secondary)
                }
            }
            .frame(width: 16)
            Text(message.text).font(.callout.weight(.medium))
            if let detail = message.detail {
                Text(detail).font(.callout).foregroundStyle(.secondary).lineLimit(2).textSelection(.enabled)
            }
            Spacer(minLength: 0)
            switch message.undo {
            case .available:
                Button("元に戻す", systemImage: "arrow.uturn.backward", action: onUndo)
                    .buttonStyle(.borderless)
                    .font(.callout)
                    .disabled(!canUndo)
            case .done:
                Label("元に戻しました", systemImage: "checkmark").font(.callout).foregroundStyle(.secondary)
            case nil:
                EmptyView()
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Theme.panel, in: .rect(cornerRadius: 12))
        .padding(.leading, message.isNested ? 60 : 36)
    }
}
