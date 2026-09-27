import AgentFiles
import SwiftUI

/// The form for a new command-line tool (`Tools/<name>.md`): its name, what it does, the command
/// line (split into words the way the file is read, CommandSyntax), its parameters (a name and what
/// to pass each; the check matches them with the {name}s in the command), whether a card comes
/// before a run, and how long a run may take.
struct NewToolForm: View {
    let directory: AgentDirectory
    let onCreated: (LibraryItem) -> Void
    @State private var name = ""
    @State private var description = ""
    @State private var command = ""
    @State private var parameters: [NameValueList.Pair] = []
    @State private var confirms = true
    @State private var timeout = ToolDefinition.defaultTimeout

    /// DefinitionLimits' number (not public); the check says it in words when it is passed.

    var body: some View {
        DefinitionForm(kind: .tool, onCreate: create, onCreated: onCreated) {
            VStack(alignment: .leading, spacing: 10) {
                InfoRow(label: "名前") {
                    VStack(alignment: .leading, spacing: 3) {
                        TextField("line-count", text: $name).textFieldStyle(.roundedBorder).font(.callout.monospaced())
                        Text("英小文字・数字・- で 32 字まで。子の tools に書く名前").font(.caption).foregroundStyle(.secondary)
                    }
                }
                InfoRow(label: "説明") {
                    VStack(alignment: .leading, spacing: 3) {
                        TextField("ファイルの行数を数える", text: $description).textFieldStyle(.roundedBorder).font(.callout)
                        HStack {
                            Text("何をするか。モデルが読む 1 行").font(.caption).foregroundStyle(.secondary)
                            Spacer(minLength: 0)
                            CharacterCount(text: description, limit: DefinitionLimits.descriptionCharacters)
                        }
                    }
                }
                InfoRow(label: "コマンド") {
                    VStack(alignment: .leading, spacing: 3) {
                        TextField("/usr/bin/wc -l {path}", text: $command).textFieldStyle(.roundedBorder).font(.callout.monospaced())
                        Text("プログラムと引数を空白で区切る。{名前} が引数の値になる。空白を含む語は \"…\" で囲む。シェルは通らない")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                InfoRow(label: "引数") {
                    VStack(alignment: .leading, spacing: 3) {
                        NameValueList(pairs: $parameters, namePlaceholder: "path", valuePlaceholder: "数えるファイルのパス", addTitle: "引数を足す")
                        Text("名前と、モデルが読む説明。コマンドの {名前} と過不足なく").font(.caption).foregroundStyle(.secondary)
                    }
                }
                InfoRow(label: "確認") {
                    VStack(alignment: .leading, spacing: 3) {
                        Toggle("実行の前に確認カードを出す", isOn: $confirms).toggleStyle(.checkbox)
                        Text("元に戻せないので、何かを書き換えるコマンドは出したままに").font(.caption).foregroundStyle(.secondary)
                    }
                }
                InfoRow(label: "時間の上限") {
                    HStack(spacing: 6) {
                        TextField("60", value: $timeout, format: .number)
                            .textFieldStyle(.roundedBorder)
                            .font(.callout)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 64)
                        Text("秒（1〜\(ToolDefinition.longestTimeout)。超えたら止める）").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private func create() async throws -> LibraryItem {
        let name = name.trimmingCharacters(in: .whitespaces)
        let parameters = try parameters.compactMap { try $0.trimmed("引数").map { ToolDefinition.Parameter(name: $0.name, description: $0.value) } }
        let definition = ToolDefinition(
            name: name, description: description.trimmingCharacters(in: .whitespaces), command: try CommandSyntax.words(in: command),
            parameters: parameters, confirms: confirms, timeout: timeout, file: DefinitionKind.tool.file(named: name, in: directory.folder))
        try await directory.create(definition)
        return LibraryItem(kind: .tool, name: definition.name)
    }
}
