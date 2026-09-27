import SwiftUI

/// A section's header in the ライブラリ list: the kind with its counts, and the button that starts
/// a new definition of that kind (a form; the file goes into the person's folder).
struct LibraryHeader: View {
    let title: String
    let onNew: () -> Void

    var body: some View {
        HStack {
            Text(title)
            Spacer(minLength: 8)
            Button(action: onNew) {
                Label("新しい", systemImage: "plus").font(.caption).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .help("フォームで作る。ファイルは自分のフォルダに書かれ、新しい会話から使われる")
        }
        // The list clips a header at its trailing edge; keep the button clear of it.
        .padding(.trailing, 12)
    }
}
