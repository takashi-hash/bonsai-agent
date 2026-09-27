import AgentFiles
import SwiftUI

/// What a command-line tool is, the detail of the ライブラリ window: its kind, what it does, the
/// command it runs (a {name} stands for that parameter's value), its parameters, whether a card
/// comes before a run, how long a run may take, which agents have it, and where its file is.
/// Nothing to switch or send: a child has it by naming it in its `tools`, and the person never
/// calls it directly.
struct ToolInfoView: View {
    let tool: AgentDirectory.Tool
    let directory: AgentDirectory

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            InfoHeader(kind: .tool, name: tool.name, description: tool.definition.description)
            Divider()
            InfoRow(label: "コマンド") {
                Text(tool.definition.command.joined(separator: " ")).font(.callout.monospaced()).textSelection(.enabled)
            }
            InfoRow(label: "引数") {
                if tool.definition.parameters.isEmpty {
                    Text("なし").font(.callout)
                } else {
                    Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 8, verticalSpacing: 4) {
                        ForEach(tool.definition.parameters, id: \.name) { parameter in
                            GridRow {
                                Text(parameter.name).font(.callout.monospaced())
                                Text(parameter.description).font(.callout).textSelection(.enabled)
                            }
                        }
                    }
                }
            }
            InfoRow(label: "確認") {
                Text(tool.definition.confirms ? "実行の前に確認カードを出す" : "出さない（confirm: no）").font(.callout)
            }
            InfoRow(label: "時間の上限") { Text("\(tool.definition.timeout) 秒").font(.callout) }
            InfoRow(label: "使える相手") {
                Text(tool.users.isEmpty ? "まだどのエージェントの tools にもありません" : tool.users.joined(separator: "、"))
                    .font(.callout)
            }
            DefinitionFileRow(file: tool.definition.file, directory: directory)
        }
        .padding(24)
        .frame(maxWidth: 560, alignment: .leading)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
