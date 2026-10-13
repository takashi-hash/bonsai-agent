import AgentCore
import AppKit
import SwiftUI

/// Shown over the conversation while the model cannot be loaded: what is missing, where the model
/// belongs, and the three ways to put it there (docs/model-setup.md 3.). Loads by itself once the
/// model is complete.
struct ModelSetupView: View {
    let setup: ModelSetup
    let onReady: @MainActor () -> Void
    @State private var choosing = false

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 6) {
                Text(setup.status == .missing ? "モデルを入れてください" : "モデルが揃っていません").font(.title2.weight(.semibold))
                Text("Bonsai Agent は Bonsai 2 27B というモデル（\(setup.pack.size.formatted(.byteCount(style: .file)))）をこの Mac の中で動かします。最初に一度だけ入れてください。")
                    .foregroundStyle(.secondary)
                if setup.status != .missing {
                    Label(setup.status.summary, systemImage: "exclamationmark.triangle.fill")
                        .symbolRenderingMode(.multicolor)
                        .font(.callout)
                }
            }
            option(symbol: "arrow.down.circle", title: "ダウンロードする") {
                download
            }
            option(symbol: "laptopcomputer.and.arrow.down", title: "別の Mac からコピーする") {
                Text("別の Mac の「\(Self.shown(setup.models))」にある「\(setup.pack.name)」フォルダを、この Mac の同じ場所に置いてください。置き終わると自動で始まります。")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
                Button("置き場所を開く") { openModels() }
            }
            option(symbol: "folder", title: "ほかの場所にあるモデルを使う") {
                Text("外付けの SSD などに「\(setup.pack.name)」フォルダがあるときは、そのフォルダを選んでください。")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Button("フォルダを選ぶ…") { choosing = true }
                if let refusal = setup.refusal {
                    Text(refusal).font(.callout).foregroundStyle(.orange)
                }
            }
        }
        .frame(maxWidth: 560, alignment: .leading)
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.background)
        .fileImporter(isPresented: $choosing, allowedContentTypes: [.folder]) { result in
            guard case .success(let folder) = result else { return }
            Task { await setup.choose(folder, onReady: onReady) }
        }
        .task { await setup.watch(onReady: onReady) }
    }

    @ViewBuilder
    private var download: some View {
        switch setup.activity {
        case .idle:
            Text("Hugging Face から取ります（残り \(setup.remainingBytes.formatted(.byteCount(style: .file)))）。止めても、次は続きから取れます。")
                .font(.callout)
                .foregroundStyle(.secondary)
            Button("ダウンロードする") { setup.startDownload(onReady: onReady) }.buttonStyle(.borderedProminent)
        case .downloading(let done, let total):
            ProgressView(value: Double(done), total: Double(max(total, 1)))
            HStack {
                Text("\(done.formatted(.byteCount(style: .file))) / \(total.formatted(.byteCount(style: .file)))")
                    .font(.callout).monospacedDigit().foregroundStyle(.secondary)
                Spacer()
                Button("止める") { setup.stopDownload() }
            }
        case .verifying:
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("中身を確かめています…").font(.callout).foregroundStyle(.secondary)
            }
        case .failed(let message):
            Text(message).font(.callout).foregroundStyle(.orange).textSelection(.enabled)
            Button("もう一度（続きから）") { setup.startDownload(onReady: onReady) }.buttonStyle(.borderedProminent)
        }
    }

    private func option(symbol: String, title: String, @ViewBuilder content: () -> some View) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: symbol).font(.title2).foregroundStyle(.tint).frame(width: 28)
            VStack(alignment: .leading, spacing: 8) {
                Text(title).font(.headline)
                content()
            }
            // Descriptions wrap instead of ending in "…".
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(16)
        .background(Theme.panel, in: .rect(cornerRadius: 12))
    }

    /// Opens the standard Models folder in the Finder (making it first, so there is a place to drop
    /// the copy).
    private func openModels() {
        try? ModelDownload.makeModelsFolder(setup.models)
        NSWorkspace.shared.open(setup.models)
    }

    /// "~/Library/Application Support/BonsaiAgent/Models"
    static func shown(_ folder: URL) -> String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        return folder.path.hasPrefix(home + "/") ? "~" + folder.path.dropFirst(home.count) : folder.path
    }
}
