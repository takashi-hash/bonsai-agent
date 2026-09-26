import AppKit
import SwiftUI

/// A code block: the language, a copy button, and the code in a monospaced font that scrolls
/// sideways instead of wrapping.
struct MarkdownCodeBlockView: View {
    let language: String?
    let code: String
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(language ?? "コード").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button(copied ? "コピーしました" : "コピー", systemImage: copied ? "checkmark" : "doc.on.doc", action: copy)
                    .buttonStyle(.borderless)
                    .font(.caption)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            Divider()
            ScrollView(.horizontal) {
                Text(code).font(.system(size: 13, design: .monospaced)).textSelection(.enabled).padding(12)
            }
        }
        .background(Theme.panel, in: .rect(cornerRadius: 10))
    }

    private func copy() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(code, forType: .string)
        copied = true
        Task {
            try? await Task.sleep(for: .seconds(1.5))
            copied = false
        }
    }
}
