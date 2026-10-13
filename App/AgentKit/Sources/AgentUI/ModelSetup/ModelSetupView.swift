import AgentCore
import AppKit
import SwiftUI

/// Shown over the conversation while the model cannot be loaded: what is missing, where the model
/// belongs, and the three ways to put it there (docs/model-setup.md 3.). Loads by itself once the
/// model is complete. When the folder the person chose is gone (a drive not plugged in), it asks
/// for that instead of offering a download.
struct ModelSetupView: View {
    let setup: ModelSetup
    let onReady: @MainActor () -> Void
    @State private var choosing = false

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            if setup.chosenFolderIsGone {
                goneFolder
            } else {
                header
                option(symbol: "arrow.down.circle", title: "ダウンロードする") {
                    download
                }
                option(symbol: "laptopcomputer.and.arrow.down", title: "別の Mac からコピーする") {
                    Text("別の Mac では、メニューの［Bonsai Agent］＞［モデルのフォルダを表示］で「\(setup.pack.name)」フォルダが出ます。それを USB メモリなどで運び、［置き場所を開く］で開くフォルダに入れてください。入れ終わると自動で始まります。")
                        .font(.callout)
                        .foregroundStyle(.secondary)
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
            credit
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

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(setup.status == .missing ? "モデルを入れてください" : "モデルが揃っていません").font(.title2.weight(.semibold))
            Text("Bonsai Agent は Bonsai 2 27B というモデル（\(Self.bytes(setup.pack.size))）をこの Mac の中で動かします。最初に一度だけ入れてください。")
                .foregroundStyle(.secondary)
            if setup.lacksMemory {
                warning("この Mac のメモリ（\(Self.memory(setup.memory))）では動きません。\(Self.memory(setup.pack.minimumMemory)) 以上のメモリが必要です。")
            }
            if setup.status != .missing {
                warning(setup.status.summary)
            }
        }
    }

    /// The folder the person chose is not there: most likely its drive is not plugged in.
    private var goneFolder: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("モデルのフォルダが見つかりません").font(.title2.weight(.semibold))
            Text("選んであったフォルダ「\(Self.shown(setup.folder))」がありません。外付けのドライブに置いているときは、つないでください。つなぐと自動で始まります。")
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
            Button("このフォルダを使うのをやめる") { Task { await setup.useStandardPlace() } }
                .padding(.top, 4)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder
    private var download: some View {
        switch setup.activity {
        case .idle:
            let continues = setup.remainingBytes < setup.pack.size
            Text("配布元（\(setup.pack.publisher)、Hugging Face）から取ります。回線によって 15 分〜1 時間ほどかかります。止めても、次は続きから取れます。")
                .font(.callout)
                .foregroundStyle(.secondary)
            room
            Button(continues ? "続きをダウンロード（残り \(Self.bytes(setup.remainingBytes))）" : "ダウンロードする") {
                setup.startDownload(onReady: onReady)
            }
            .buttonStyle(.borderedProminent)
            .disabled(setup.lacksMemory || !setup.hasRoom)
        case .downloading(let done, let total):
            ProgressView(value: Double(done), total: Double(max(total, 1)))
            HStack {
                Text("\(Self.bytes(done)) / \(Self.bytes(total))" + (setup.remainingTime.map { "・残り約 \(Self.duration($0))" } ?? ""))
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

    /// The disk space the download needs, and whether this Mac has it.
    @ViewBuilder
    private var room: some View {
        let needed = "空きが \(Self.bytes(setup.neededBytes)) 必要です"
        if let free = setup.freeBytes {
            if setup.hasRoom {
                Text("\(needed)（今の空き \(Self.bytes(free))）").font(.callout).foregroundStyle(.secondary)
            } else {
                warning("\(needed)。今の空きは \(Self.bytes(free)) です。ファイルを消すなどして空けてください")
            }
        }
    }

    /// Who made the model and under which license (the license asks for credit to go with it).
    private var credit: some View {
        HStack(spacing: 4) {
            Text("Bonsai 2 27B は \(setup.pack.publisher) のモデルです（\(setup.pack.license)、\(setup.pack.basedOn) をもとにしたもの）。")
                .foregroundStyle(.secondary)
            Link("配布元のページ", destination: setup.pack.page)
        }
        .font(.footnote)
    }

    private func warning(_ text: String) -> some View {
        Label(text, systemImage: "exclamationmark.triangle.fill")
            .symbolRenderingMode(.multicolor)
            .font(.callout)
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

    /// "8.6 GB"
    static func bytes<Size: BinaryInteger>(_ size: Size) -> String {
        Int64(size).formatted(.byteCount(style: .file))
    }

    /// "16 GB" for memory, which is counted in 1,024s.
    static func memory(_ size: UInt64) -> String {
        Int64(size).formatted(.byteCount(style: .memory))
    }

    /// "12分", "1時間 7分" (rounded up, so never 0).
    static func duration(_ duration: Duration) -> String {
        duration.formatted(.units(allowed: [.hours, .minutes], width: .abbreviated, maximumUnitCount: 2, fractionalPart: .hide(rounded: .up)))
    }

    /// "~/Library/Application Support/BonsaiAgent/Models"
    static func shown(_ folder: URL) -> String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        return folder.path.hasPrefix(home + "/") ? "~" + folder.path.dropFirst(home.count) : folder.path
    }
}
