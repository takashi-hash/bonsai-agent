import AgentFiles
import SwiftUI

/// What an MCP server is, the detail of the ライブラリ window: its kind, what it offers, the
/// command that starts it, whether a card comes before its tools run, the tools it returned (by the
/// name a child's `tools` gives them) with the agents that have one of them (links to their
/// pages), why it could not be used when it could not, and where its file is. Nothing to switch or
/// send: a child has its tools by naming them, and the person never calls them directly.
struct ServerInfoView: View {
    let server: AgentDirectory.Server
    let directory: AgentDirectory
    /// Shows another item of the window (an agent that has one of these tools).
    let select: (LibraryItem) -> Void

    /// The agents whose `tools` name one of this server's tools, as "@name" with their pages.
    private var users: [(name: String, item: LibraryItem?)] {
        directory.users(ofTools: server.tools).map { ("@\($0)", LibraryItem(kind: .agent, name: $0)) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            InfoHeader(kind: .server, name: server.name, description: server.definition.description)
            Divider()
            InfoRow(label: "起動コマンド") {
                Text(CommandSyntax.line(server.definition.command)).font(.callout.monospaced()).textSelection(.enabled)
            }
            if !server.definition.environment.isEmpty {
                InfoRow(label: "環境変数") {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(server.definition.environment.keys.sorted().joined(separator: ", ")).font(.callout.monospaced()).textSelection(.enabled)
                        Text("起動時に渡す。値はファイルにだけある").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            InfoRow(label: "確認") {
                Text(
                    server.definition.confirms
                        ? "ツールの実行の前に確認カードを出す（サーバーが読むだけと印を付けたツールは出さない）" : "出さない（confirm: no）"
                )
                .font(.callout)
            }
            InfoRow(label: "ツール") {
                VStack(alignment: .leading, spacing: 3) {
                    if server.tools.isEmpty {
                        Text(server.problem == nil ? "なし" : "取れませんでした").font(.callout)
                    } else {
                        Text(server.tools.joined(separator: "\n")).font(.callout.monospaced()).textSelection(.enabled)
                        Text("子の tools にはこの名前を書く").font(.caption).foregroundStyle(.secondary)
                        HStack(alignment: .top, spacing: 6) {
                            Text("使っている子:").font(.callout).foregroundStyle(.secondary)
                            NameList(names: users, empty: "まだどのエージェントの tools にもありません", select: select).font(.callout)
                        }
                        .padding(.top, 4)
                    }
                }
            }
            if let problem = server.problem {
                InfoRow(label: "問題") {
                    Label {
                        Text(problem).font(.callout).textSelection(.enabled)
                    } icon: {
                        Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                    }
                }
            }
            DefinitionFileRow(file: server.definition.file, directory: directory)
        }
        .infoPage()
    }
}
