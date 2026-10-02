import SwiftUI

/// The end of a row whose call changed something: 元に戻す while it can be taken back, 元に戻しました
/// once it was; nothing for a call that changed nothing. Tool rows and procedure cards share it.
struct UndoControl: View {
    let undo: ChatTranscript.Message.Undo?
    let canUndo: Bool
    let onUndo: () -> Void

    var body: some View {
        switch undo {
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
}
