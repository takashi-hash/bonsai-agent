import AppKit
public import SwiftUI

/// The window the settings' "アプリのデータを消す…" opens (docs/uninstall.md 3.1): the person picks how much, sees
/// every place with its size and whether it is removed for good or moved to the Trash, and only
/// then removes it. "やめる" is the default button; nothing starts while the chat is working. The
/// app quits afterwards.
public struct EraseDataView: View {
    public static let windowID = "erase-data"

    private let eraser: any AppDataErasing
    private let conversations: ConversationList
    @State private var scope: DataScope = .conversations
    @State private var erasing = false
    @State private var result: ErasureResult?
    @State private var failure: String?
    @Environment(\.dismissWindow) private var dismissWindow

    public init(eraser: any AppDataErasing, conversations: ConversationList) {
        self.eraser = eraser
        self.conversations = conversations
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let result {
                done(result)
            } else {
                choose
            }
        }
        .padding(24)
        .frame(width: 560, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var choose: some View {
        // Read once per drawing: the sizes walk the folders.
        let items = eraser.items(in: scope)
        return VStack(alignment: .leading, spacing: 16) {
            Text("アプリのデータを消す").font(.title2.weight(.semibold))
            Text("アプリをゴミ箱に入れただけでは、会話やモデルはこの Mac に残ります。消したいものを選んでください。作業フォルダのファイルは消しません。")
                .foregroundStyle(.secondary)
            Picker("消すもの", selection: $scope) {
                ForEach(DataScope.allCases) { scope in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(scope.title)
                        Text(scope.detail).font(.callout).foregroundStyle(.secondary)
                    }
                    .tag(scope)
                }
            }
            .pickerStyle(.radioGroup)
            .labelsHidden()
            list(items)
            if scope == .everything {
                HStack {
                    Text("残したい定義ファイルがあれば、先に写してください。").font(.callout)
                    Button("定義のフォルダを開く") { NSWorkspace.shared.open(eraser.definitionsFolder) }
                }
            }
            if let failure {
                Text(failure).font(.callout).foregroundStyle(.orange).textSelection(.enabled)
            }
            if conversations.isWorking {
                Label("回答や定型処理が終わってから消せます", systemImage: "hourglass").font(.callout)
            }
            HStack {
                Spacer()
                Button("やめる") { dismissWindow(id: Self.windowID) }
                    .keyboardShortcut(.defaultAction)
                Button(role: .destructive) { erase() } label: { Text("消す").foregroundStyle(.red) }
                    .disabled(erasing || conversations.isWorking || items.isEmpty)
            }
        }
    }

    private func list(_ items: [DataItem]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if items.isEmpty {
                Text("消すものはありません").font(.callout).foregroundStyle(.secondary)
            }
            ForEach(items) { item in
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(item.name)
                        Text(Self.shown(item.place)).font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                    }
                    Spacer()
                    Text(Self.bytes(item.bytes)).monospacedDigit().foregroundStyle(.secondary)
                    Text(item.disposal == .delete ? "完全に消す" : "ゴミ箱へ")
                        .font(.caption)
                        .foregroundStyle(item.disposal == .delete ? .red : .secondary)
                        .frame(width: 64, alignment: .trailing)
                }
            }
            if items.contains(where: { $0.disposal == .delete }) {
                Text("「完全に消す」ものは、ゴミ箱を通らないので元に戻せません。会話やログインがゴミ箱から読めてしまわないためです。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(12)
        .background(Theme.panel, in: .rect(cornerRadius: 10))
    }

    private func done(_ result: ErasureResult) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("消しました").font(.title2.weight(.semibold))
            Text("\(Self.bytes(result.freedBytes)) を空けました。アプリを終了します。")
            if !result.keptFiles.isEmpty {
                Text("アプリのフォルダにあなたが置いたもの（\(result.keptFiles.joined(separator: "、"))）は残しました。")
                    .foregroundStyle(.secondary)
            }
            if scope == .everything {
                Text("アプリをゴミ箱に入れれば、アンインストールは終わりです。").foregroundStyle(.secondary)
            }
            HStack {
                Spacer()
                Button("終了する") { NSApp.terminate(nil) }.keyboardShortcut(.defaultAction)
            }
        }
    }

    private func erase() {
        erasing = true
        failure = nil
        Task {
            do {
                result = try await eraser.erase(scope)
            } catch {
                // The keys for other Macs may fail too (the keychain): PeerProblem has their words.
                failure = "消せませんでした: \(PeerProblem(error).text)"
            }
            erasing = false
        }
    }

    private static func shown(_ place: DataItem.Place) -> String {
        switch place {
        case .file(let url): url.tildePath
        case .keychain: "ログインキーチェーンの項目"
        }
    }

    static func bytes(_ size: Int64) -> String {
        size.formatted(.byteCount(style: .file))
    }
}
