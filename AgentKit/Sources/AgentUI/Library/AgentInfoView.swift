import AgentFiles
import SwiftUI

/// What an agent is, the detail of the ライブラリ window: its kind, when to ask it, its tools and
/// skills (each a link to its page, where it has one), its instructions, where its file is,
/// whether the parent's list shows it, and a button that puts "@name" in the chat's composer.
struct AgentInfoView: View {
    let agent: AgentDirectory.Agent
    let directory: AgentDirectory
    /// Shows another item of the window (a tool or skill named here).
    let select: (LibraryItem) -> Void
    let onMention: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            InfoHeader(kind: .agent, name: "@\(agent.name)", description: agent.definition.description)
            Divider()
            InfoRow(label: "ツール") {
                NameList(names: agent.definition.tools.map { ($0, directory.item(forTool: $0)) }, empty: "なし", select: select)
                    .font(.callout.monospaced())
            }
            InfoRow(label: "スキル") {
                NameList(names: agent.skills.map { ($0.name, directory.item(for: $0.name, kind: .skill)) }, empty: "なし", select: select)
                    .font(.callout.monospaced())
            }
            InfoRow(label: "指示文") {
                ScrollView {
                    Text(agent.definition.instructions).font(.callout).textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxHeight: 140)
            }
            DefinitionFileRow(file: agent.definition.file, directory: directory)
            ListedRow(
                isListed: directory.isListed(agent), hasRoom: directory.hasRoomForAgents, listedCount: directory.listedAgents.count,
                limit: DefinitionLimits.listedAgents, hint: "@\(agent.name) で頼める"
            ) { directory.setListed(agent, $0) }
            Divider()
            Button("@\(agent.name) で頼む", systemImage: "at", action: onMention)
                .help("入力欄に @\(agent.name) を入れる。次のメッセージを親を通さずこのエージェントに頼む")
        }
        .infoPage()
    }
}
