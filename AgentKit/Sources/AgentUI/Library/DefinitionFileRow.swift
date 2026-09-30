import AgentFiles
import AppKit
import SwiftUI

/// Where a definition comes from, and how to get at the file: one that came with the app is copied
/// into the person's folder (the copy then replaces it), one of the person's is shown in Finder.
struct DefinitionFileRow: View {
    let file: URL
    let directory: AgentDirectory
    @State private var failure: String?

    var body: some View {
        InfoRow(label: "ファイル") {
            VStack(alignment: .leading, spacing: 6) {
                if directory.isBuiltIn(file) {
                    Text("アプリに入っているもの").font(.callout)
                    Button("自分のフォルダに写して編集…") { Task { await copyAndReveal() } }
                        .help("\(directory.folder.path) に写して Finder で表示する。写したものが新しい会話から使われる")
                } else {
                    Text((file.path as NSString).abbreviatingWithTildeInPath).font(.callout).lineLimit(2).truncationMode(.middle)
                    Button("Finder で表示") { NSWorkspace.shared.activateFileViewerSelecting([file]) }
                }
                if let failure {
                    Text(failure).font(.caption).foregroundStyle(.red)
                }
            }
            .controlSize(.small)
        }
    }

    private func copyAndReveal() async {
        do {
            let copy = try await directory.copyBuiltIn(file)
            NSWorkspace.shared.activateFileViewerSelecting([copy])
        } catch {
            failure = "写せませんでした: \(error.localizedDescription)"
        }
    }
}
