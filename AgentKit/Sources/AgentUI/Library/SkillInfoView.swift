import AgentFiles
import SwiftUI

/// What a skill is, the detail of the ライブラリ window: its kind, when it is read, the tools its
/// steps use, who may read it (the tools and the agents are links to their pages), the steps,
/// where its file is, whether the parent's list shows it (a skill only children can read is never
/// there, and says so), and a button that puts "/name" in the
/// chat's composer.
struct SkillInfoView: View {
    let skill: AgentDirectory.Skill
    let directory: AgentDirectory
    /// Shows another item of the window (an agent or tool named here).
    let select: (LibraryItem) -> Void
    let onUse: () -> Void

    /// Who may read it, as the details write them: アシスタント (no page of its own), then the
    /// agents by "@name".
    private var readers: [(name: String, item: LibraryItem?)] {
        (skill.readableByParent ? [("アシスタント", nil)] : []) + skill.readers.map { ("@\($0)", directory.item(for: $0, kind: .agent)) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            InfoHeader(kind: .skill, name: skill.name, description: skill.definition.description)
            Divider()
            InfoRow(label: "使うツール") {
                NameList(names: skill.definition.tools.map { ($0, directory.item(forTool: $0)) }, empty: "なし", select: select)
                    .font(.callout.monospaced())
            }
            InfoRow(label: "読める相手") {
                NameList(names: readers, empty: "なし", select: select).font(.callout)
            }
            InfoRow(label: "手順") {
                ScrollView {
                    Text(skill.definition.steps).font(.callout).textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxHeight: 180)
            }
            DefinitionFileRow(file: skill.definition.file, directory: directory)
            if skill.readableByParent {
                ListedRow(
                    isListed: directory.isListed(skill), listedCount: directory.listedSkills.count,
                    limit: DefinitionLimits.listedSkills, hint: "/\(skill.name) で使える"
                ) { directory.setListed(skill, $0) }
            } else {
                InfoRow(label: "常時") {
                    Text("親の一覧には載らない（親が持たないツールを使う）。読める相手が自分の一覧から読む")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            Divider()
            Button("/\(skill.name) で使う", systemImage: "text.insert", action: onUse)
                .help("入力欄に /\(skill.name) を入れる。次のメッセージにこの手順を付けて送る")
        }
        .infoPage()
    }
}
