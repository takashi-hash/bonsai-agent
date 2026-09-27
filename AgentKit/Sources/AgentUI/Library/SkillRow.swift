import AgentFiles
import SwiftUI

/// One skill in the ライブラリ list: its name and when it is read, with 常時 when it is listed and
/// that matters (some are not).
struct SkillRow: View {
    let skill: AgentDirectory.Skill
    let isTagged: Bool

    var body: some View {
        Label {
            HStack(spacing: 6) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(skill.name).fontWeight(.medium)
                    Text(skill.definition.description).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 0)
                if isTagged {
                    SidebarBadge(text: "常時", help: "親の一覧に載っていて、モデルが自分で読める")
                }
            }
        } icon: {
            Image(systemName: DefinitionKind.skill.symbol).foregroundStyle(.secondary)
        }
    }
}
