import AgentFiles
import SwiftUI

/// What a skill is, the detail of the ライブラリ window: its kind, when it is read, the tools its
/// steps use, who may read it, the steps, where its file is, whether the parent's list shows it,
/// and a button that puts "/name" in the chat's composer.
struct SkillInfoView: View {
    let skill: AgentDirectory.Skill
    let directory: AgentDirectory
    let onUse: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            InfoHeader(kind: .skill, name: skill.name, description: skill.definition.description)
            Divider()
            InfoRow(label: "使うツール") {
                Text(skill.definition.tools.isEmpty ? "なし" : skill.definition.tools.joined(separator: ", ")).font(.callout.monospaced())
            }
            InfoRow(label: "読める相手") { Text(skill.readers.isEmpty ? "なし" : skill.readers.joined(separator: ", ")).font(.callout) }
            InfoRow(label: "手順") {
                ScrollView {
                    Text(skill.definition.steps).font(.callout).textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxHeight: 180)
            }
            DefinitionFileRow(file: skill.definition.file, directory: directory)
            ListedRow(
                isListed: directory.isListed(skill), listedCount: directory.listedSkills.count,
                limit: DefinitionLimits.listedSkills, hint: "/\(skill.name) で使える"
            ) { directory.setListed(skill, $0) }
            Divider()
            Button("/\(skill.name) で使う", systemImage: "text.insert", action: onUse)
                .help("入力欄に /\(skill.name) を入れる。次のメッセージにこの手順を付けて送る")
        }
        .padding(24)
        .frame(maxWidth: 560, alignment: .leading)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
