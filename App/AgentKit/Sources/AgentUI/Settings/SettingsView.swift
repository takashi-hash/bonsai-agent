import AgentCore
import AppKit
import SwiftUI

/// The settings window (⌘,): where the model is and choosing another folder, how long a conversation
/// grows before it is summed up, the person's other Macs (PeerSettingsSection), and erasing the
/// app's data or the steps to uninstall it.
public struct SettingsView: View {
    private let modelSetup: ModelSetup
    private let peers: PeerService
    @AppStorage(Compaction.limitKey) private var compactAt = Compaction.defaultLimit
    @State private var choosingFolder = false
    /// Said after the folder changed: the loaded model stays until the app starts again.
    @State private var folderNote: String?
    @Environment(\.openWindow) private var openWindow

    public init(modelSetup: ModelSetup, peers: PeerService) {
        self.modelSetup = modelSetup
        self.peers = peers
    }

    public var body: some View {
        Form {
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
                HStack {
                    Button("Finder で表示") { showFolder() }
                    Button("別のフォルダを使う…") { choosingFolder = true }
                    if modelSetup.folder != modelSetup.standardFolder {
                        Button("標準の場所に戻す") { Task { await useStandardPlace() } }
                    }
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
            Section("会話") {
                Picker("会話を整理する長さ", selection: $compactAt) {
                    ForEach(CompactionLength.allCases) { length in
                        Text("\(length.title)（\(length.rawValue.formatted()) トークン）").tag(length.rawValue)
                    }
                    if CompactionLength(rawValue: compactAt) == nil {
                        Text("今の値（\(compactAt.formatted()) トークン）").tag(compactAt)
                    }
                }
                Text((CompactionLength(rawValue: compactAt)?.detail ?? "")
                    + "この長さを超えると、それまでの話を短くまとめて新しい会話で続けます。次の答えから変わります。")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            PeerSettingsSection(peers: peers)
            Section("データ") {
                HStack {
                    Button("アプリのデータを消す…") { openWindow(id: EraseDataView.windowID) }
                    Button("アンインストールのしかた") { openWindow(id: UninstallHelpView.windowID) }
                }
                Text("会話・モデル・定義ファイルなどを、この Mac から消せます。アプリをゴミ箱に入れただけでは消えません。")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 560)
        .fixedSize(horizontal: false, vertical: true)
        .fileImporter(isPresented: $choosingFolder, allowedContentTypes: [.folder]) { result in
            guard case .success(let folder) = result else { return }
            Task { await choose(folder) }
        }
        .onAppear { modelSetup.refreshStatus() }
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
