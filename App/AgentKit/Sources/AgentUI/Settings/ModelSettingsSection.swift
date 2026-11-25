import AgentCore
import AppKit
import SwiftUI

/// The 「モデル」 section of the settings' 「一般」 tab: where the model is and whether it is ready,
/// showing its folder in the Finder (to carry it to another Mac), and choosing another folder or
/// going back to the standard place. Refreshing the status and the folder chooser hang on the rows
/// they belong to, not on the section: a Form may apply a section's modifiers to every row.
struct ModelSettingsSection: View {
    let modelSetup: ModelSetup
    @State private var choosingFolder = false
    /// Said after the folder changed: the loaded model stays until the app starts again.
    @State private var folderNote: String?

    var body: some View {
        Section("モデル") {
            LabeledContent("場所") {
                Text(modelSetup.folder.tildePath)
                    .textSelection(.enabled)
                    .lineLimit(2)
                    .truncationMode(.middle)
            }
            LabeledContent("状態") {
                Text(modelSetup.status == .ready
                    ? "使えます（\(modelSetup.installedBytes.formatted(.byteCount(style: .file)))）"
                    : modelSetup.status.summary)
            }
            .onAppear { modelSetup.refreshStatus() }
            HStack {
                Button("Finder で表示") { showFolder() }
                Button("別のフォルダを使う…") { choosingFolder = true }
                if modelSetup.folder != modelSetup.standardFolder {
                    Button("標準の場所に戻す") { Task { await useStandardPlace() } }
                }
            }
            .fileImporter(isPresented: $choosingFolder, allowedContentTypes: [.folder]) { result in
                guard case .success(let folder) = result else { return }
                Task { await choose(folder) }
            }
            if let refusal = modelSetup.refusal {
                Text(refusal).foregroundStyle(.orange)
            }
            if let folderNote {
                Text(folderNote).foregroundStyle(.secondary)
            }
            Text("別の Mac にモデルを運ぶときは、［Finder で表示］で出るフォルダを写してください。")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
    }

    private func showFolder() {
        let folder = modelSetup.folder
        if FileManager.default.fileExists(atPath: folder.path) {
            NSWorkspace.shared.activateFileViewerSelecting([folder])
        } else {
            NSWorkspace.shared.open(folder.deletingLastPathComponent())
        }
    }

    private func choose(_ folder: URL) async {
        folderNote = nil
        await modelSetup.choose(folder) {
            folderNote = "次に起動したときから、このフォルダのモデルを使います。"
        }
    }

    private func useStandardPlace() async {
        await modelSetup.useStandardPlace()
        folderNote = modelSetup.status == .ready
            ? "次に起動したときから、標準の場所のモデルを使います。"
            : "次に起動すると、標準の場所にモデルを入れる案内が出ます。"
    }
}
