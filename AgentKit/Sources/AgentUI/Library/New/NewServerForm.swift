import AgentFiles
import SwiftUI

/// The form for a new MCP server (`MCP/<name>.md`): its name, what it offers, the command that
/// starts it (split into words the way the file is read, CommandSyntax), the variables it is
/// started with, and whether a card comes before its tools run. Once the file is written the definitions are read again, which starts
/// the server; the tools it returns then show in its details.
struct NewServerForm: View {
    let directory: AgentDirectory
    let onCreated: (LibraryItem) -> Void
    @State private var name = ""
    @State private var description = ""
    @State private var command = ""
    @State private var confirms = true
    @State private var variables: [NameValueList.Pair] = []

    /// DefinitionLimits' number (not public); the check says it in words when it is passed.

    var body: some View {
        DefinitionForm(kind: .server, onCreate: create, onCreated: onCreated) {
            VStack(alignment: .leading, spacing: 10) {
                InfoRow(label: "名前") {
                    VStack(alignment: .leading, spacing: 3) {
                        TextField("glossary", text: $name).textFieldStyle(.roundedBorder).font(.callout.monospaced())
                        Text("英小文字・数字・- で 32 字まで。ツール名の前に付く（名前-ツール）").font(.caption).foregroundStyle(.secondary)
                    }
                }
                InfoRow(label: "説明") {
                    VStack(alignment: .leading, spacing: 3) {
                        TextField("社内の用語集を引くサーバー", text: $description).textFieldStyle(.roundedBorder).font(.callout)
                        HStack {
                            Text("何を提供するか。ライブラリと確認カードの 1 行").font(.caption).foregroundStyle(.secondary)
                            Spacer(minLength: 0)
                            CharacterCount(text: description, limit: DefinitionLimits.descriptionCharacters)
                        }
                    }
                }
                InfoRow(label: "起動コマンド") {
                    VStack(alignment: .leading, spacing: 3) {
                        TextField("/usr/bin/python3 ~/mcp/glossary.py", text: $command).textFieldStyle(.roundedBorder).font(.callout.monospaced())
                        Text("標準入出力で MCP を話すプログラム。空白で区切り、空白を含む語は \"…\" で囲む。シェルは通らない")
                            .font(.caption).foregroundStyle(.secondary)
                        Text("作成すると起動し、返ってきたツールが中身に出る").font(.caption).foregroundStyle(.secondary)
                    }
                }
                InfoRow(label: "環境変数") {
                    VStack(alignment: .leading, spacing: 3) {
                        NameValueList(pairs: $variables, namePlaceholder: "API_KEY", valuePlaceholder: "値", addTitle: "環境変数を足す")
                        Text("起動時に渡す鍵や設定。値はファイルにそのまま書かれる").font(.caption).foregroundStyle(.secondary)
                    }
                }
                InfoRow(label: "確認") {
                    VStack(alignment: .leading, spacing: 3) {
                        Toggle("ツールの実行の前に確認カードを出す", isOn: $confirms).toggleStyle(.checkbox)
                        Text("サーバーが読むだけと印を付けたツールは出さない。元に戻せない").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private func create() async throws -> LibraryItem {
        let name = name.trimmingCharacters(in: .whitespaces)
        var environment: [String: String] = [:]
        for pair in variables {
            guard let (key, value) = try pair.trimmed("環境変数") else { continue }
            guard environment[key] == nil else { throw CreationProblem("環境変数 \(key) が 2 回あります") }
            environment[key] = value
        }
        let definition = ServerDefinition(
            name: name, description: description.trimmingCharacters(in: .whitespaces), command: try CommandSyntax.words(in: command),
            confirms: confirms, environment: environment, file: DefinitionKind.server.file(named: name, in: directory.folder))
        try await directory.create(definition)
        return LibraryItem(kind: .server, name: definition.name)
    }
}
