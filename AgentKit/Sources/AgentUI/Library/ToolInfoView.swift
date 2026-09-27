import AgentFiles
import SwiftUI

/// What a command-line tool is, the detail of the ライブラリ window: its kind, what it does, the
/// command it runs (a {name} stands for that parameter's value), its parameters, whether a card
/// comes before a run, how long a run may take, which agents have it (links to their pages), and
/// where its file is.
/// Nothing to switch or send: a child has it by naming it in its `tools`, and the person never
/// calls it directly.
struct ToolInfoView: View {
    let tool: ToolDefinition
    let directory: AgentDirectory
    /// Shows another item of the window (an agent that has this tool).
    let select: (LibraryItem) -> Void

    /// The agents whose `tools` name it, as "@name" with their pages.
    private var users: [(name: String, item: LibraryItem?)] {
        directory.users(ofTool: tool.name).map { ("@\($0)", LibraryItem(kind: .agent, name: $0)) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            InfoHeader(kind: .tool, name: tool.name, description: tool.description)
            Divider()
            InfoRow(label: "コマンド") {
                Text(CommandSyntax.line(tool.command)).font(.callout.monospaced()).textSelection(.enabled)
            }
            InfoRow(label: "引数") {
                if tool.parameters.isEmpty {
                    Text("なし").font(.callout)
                } else {
                    Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 8, verticalSpacing: 4) {
                        ForEach(tool.parameters, id: \.name) { parameter in
                            GridRow {
                                Text(parameter.name).font(.callout.monospaced())
                                Text(parameter.description).font(.callout).textSelection(.enabled)
                            }
                        }
                    }
                }
            }
            InfoRow(label: "確認") {
                Text(tool.confirms ? "実行の前に確認カードを出す" : "出さない（confirm: no）").font(.callout)
            }
            InfoRow(label: "時間の上限") { Text("\(tool.timeout) 秒").font(.callout) }
            InfoRow(label: "使える相手") {
                NameList(names: users, empty: "まだどのエージェントの tools にもありません", select: select).font(.callout)
            }
            DefinitionFileRow(file: tool.file, directory: directory)
        }
        .infoPage()
    }
}
