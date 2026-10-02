import AgentFiles
import SwiftUI

/// The form for a new command-line tool (`Tools/<name>.md`). Besides the name and what it does:
/// the command line (split into words the way the file is read, CommandSyntax), its parameters (a
/// name and what to pass each; the check matches them with the {name}s in the command), whether a
/// card comes before a run, and how long a run may take.
struct NewToolForm: View {
    let directory: AgentDirectory
    let onCreated: (LibraryItem) -> Void
    @State private var command = ""
    @State private var parameters: [NameValueList.Pair] = []
    @State private var confirms = true
    @State private var timeout = ToolDefinition.defaultTimeout

    var body: some View {
        DefinitionForm(directory: directory, make: definition, onCreated: onCreated) {
            FormRow(label: "コマンド", hint: "プログラムと引数を空白で区切る。{名前} が引数の値になる。空白を含む語は \"…\" で囲む。シェルは通らない") {
                TextField("/usr/bin/wc -l {path}", text: $command).textFieldStyle(.roundedBorder).font(.callout.monospaced())
            }
            FormRow(label: "引数", hint: "名前と、モデルが読む説明。コマンドの {名前} と過不足なく") {
                NameValueList(pairs: $parameters, namePlaceholder: "path", valuePlaceholder: "数えるファイルのパス", addTitle: "引数を足す")
            }
            FormRow(label: "確認", hint: "元に戻せないので、何かを書き換えるコマンドは出したままに") {
                Toggle("実行の前に確認カードを出す", isOn: $confirms).toggleStyle(.checkbox)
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

    private func definition(name: String, description: String, file: URL) throws -> ToolDefinition {
        let parameters = try parameters.compactMap { try $0.trimmed("引数").map { ToolDefinition.Parameter(name: $0.name, description: $0.value) } }
        return ToolDefinition(
            name: name, description: description, command: try CommandSyntax.words(in: command), parameters: parameters,
            confirms: confirms, timeout: timeout, file: file)
    }
}
