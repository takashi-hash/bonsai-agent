import AgentFiles
import SwiftUI

/// The form for a new MCP server (`MCP/<name>.md`). Besides the name and what it offers: the
/// command that starts it (split into words the way the file is read, CommandSyntax), the
/// variables it is started with, and whether a card comes before its tools run. Once the file is
/// written the definitions are read again, which starts the server; the tools it returns then
/// show in its details.
struct NewServerForm: View {
    let directory: AgentDirectory
    let onCreated: (LibraryItem) -> Void
    @State private var command = ""
    @State private var confirms = true
    @State private var variables: [NameValueList.Pair] = []

    var body: some View {
        DefinitionForm(directory: directory, make: definition, onCreated: onCreated) {
            FormRow(
                label: "起動コマンド", hint: "標準入出力で MCP を話すプログラム。空白で区切り、空白を含む語は \"…\" で囲む。シェルは通らない",
                "作成すると起動し、返ってきたツールが中身に出る"
            ) {
                TextField("/usr/bin/python3 ~/mcp/glossary.py", text: $command).textFieldStyle(.roundedBorder).font(.callout.monospaced())
            }
            FormRow(label: "環境変数", hint: "起動時に渡す鍵や設定。値はファイルにそのまま書かれる") {
                NameValueList(pairs: $variables, namePlaceholder: "API_KEY", valuePlaceholder: "値", addTitle: "環境変数を足す")
            }
            FormRow(label: "確認", hint: "サーバーが読むだけと印を付けたツールは出さない。元に戻せない") {
                Toggle("ツールの実行の前に確認カードを出す", isOn: $confirms).toggleStyle(.checkbox)
            }
        }
    }

    private func definition(name: String, description: String, file: URL) throws -> ServerDefinition {
        let environment = try variables.compactMap { try $0.trimmed("環境変数") }
            .map { ServerDefinition.Variable(name: $0.name, value: $0.value) }
        return ServerDefinition(
            name: name, description: description, command: try CommandSyntax.words(in: command), confirms: confirms,
            environment: environment, file: file)
    }
}
