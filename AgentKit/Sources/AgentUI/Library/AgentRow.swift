import AgentFiles
import SwiftUI

/// One child agent in the ライブラリ list: "@name" and when to ask it, with 常時 when it is listed
/// and that matters (some are not).
struct AgentRow: View {
    let agent: AgentDirectory.Agent
    let isTagged: Bool

    var body: some View {
        Label {
            HStack(spacing: 6) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("@\(agent.name)").fontWeight(.medium)
                    Text(agent.definition.description).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 0)
                if isTagged {
                    SidebarBadge(text: "常時", help: "親の一覧に載っていて、モデルが自分で頼める")
                }
            }
        } icon: {
            Image(systemName: DefinitionKind.agent.symbol).foregroundStyle(.secondary)
        }
    }
}
