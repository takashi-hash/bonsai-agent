import AgentFiles
import SwiftUI

/// The ライブラリ window: the child agents and skills, with what each one is. The list on the left
/// shows the listed ones (常時) first and folds the rest under "ほか n", finds any by name or
/// description, and ends with each kind's folder button; the detail on the right shows the
/// selected one (AgentInfoView, SkillInfoView), where 常時 is switched.
public struct LibraryView: View {
    let agents: AgentDirectory
    @State private var selection: LibraryItem?
    @State private var filter = ""
    @AppStorage("library.agents.others") private var showsOtherAgents = false
    @AppStorage("library.skills.others") private var showsOtherSkills = false

    public init(agents: AgentDirectory) {
        self.agents = agents
    }

    public var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                Section {
                    agentRows
                    let problems = agents.problems.filter { !$0.isAboutSkill }
                    if !problems.isEmpty {
                        DefinitionProblemsRow(problems: problems)
                    }
                    DefinitionsButton(
                        title: "エージェントのフォルダを開く…", folder: Definitions.agentsFolder(in: agents.folder),
                        help: "自分のエージェントを置くフォルダ（Agents/<名前>.md）を Finder で開く。新しい会話から使われる")
                } header: {
                    Text(Self.title("エージェント", total: agents.agents.count, listed: agents.listedAgents.count))
                }
                Section {
                    skillRows
                    let problems = agents.problems.filter(\.isAboutSkill)
                    if !problems.isEmpty {
                        DefinitionProblemsRow(problems: problems)
                    }
                    DefinitionsButton(
                        title: "スキルのフォルダを開く…", folder: Definitions.skillsFolder(in: agents.folder),
                        help: "自分のスキルを置くフォルダ（Skills/<名前>/SKILL.md）を Finder で開く。新しい会話から使われる")
                } header: {
                    Text(Self.title("スキル", total: agents.skills.count, listed: agents.listedSkills.count))
                }
            }
            .listStyle(.sidebar)
            .listItemTint(.monochrome)
            .labelStyle(SidebarLabelStyle())
            .searchable(text: $filter, placement: .sidebar, prompt: "名前や説明で絞り込む")
            .navigationSplitViewColumnWidth(min: 240, ideal: 280, max: 400)
        } detail: {
            detail
        }
        .navigationTitle("ライブラリ")
        .frame(minWidth: 760, minHeight: 480)
    }

    /// "スキル  145（常時 10）"; the listed count only when some are not listed.
    static func title(_ label: String, total: Int, listed: Int) -> String {
        listed < total ? "\(label)  \(total)（常時 \(listed)）" : "\(label)  \(total)"
    }

    /// The listed agents, then the others folded away; while filtering, every match in one list.
    /// The 常時 word is shown only when some are not listed, so a small setup stays plain.
    @ViewBuilder private var agentRows: some View {
        let others = agents.otherAgents
        let tagged = !others.isEmpty
        if filter.isEmpty {
            ForEach(agents.listedAgents) { agent in
                AgentRow(agent: agent, isTagged: tagged).tag(LibraryItem.agent(agent.name))
            }
            if tagged {
                FoldRow(count: others.count, isExpanded: $showsOtherAgents)
                if showsOtherAgents {
                    ForEach(others) { agent in
                        AgentRow(agent: agent, isTagged: false).tag(LibraryItem.agent(agent.name))
                    }
                }
            }
        } else {
            ForEach(agents.agents(matching: filter)) { agent in
                AgentRow(agent: agent, isTagged: tagged && agents.isListed(agent)).tag(LibraryItem.agent(agent.name))
            }
        }
    }

    @ViewBuilder private var skillRows: some View {
        let others = agents.otherSkills
        let tagged = !others.isEmpty
        if filter.isEmpty {
            ForEach(agents.listedSkills) { skill in
                SkillRow(skill: skill, isTagged: tagged).tag(LibraryItem.skill(skill.name))
            }
            if tagged {
                FoldRow(count: others.count, isExpanded: $showsOtherSkills)
                if showsOtherSkills {
                    ForEach(others) { skill in
                        SkillRow(skill: skill, isTagged: false).tag(LibraryItem.skill(skill.name))
                    }
                }
            }
        } else {
            ForEach(agents.skills(matching: filter)) { skill in
                SkillRow(skill: skill, isTagged: tagged && agents.isListed(skill)).tag(LibraryItem.skill(skill.name))
            }
        }
    }

    @ViewBuilder private var detail: some View {
        switch selection {
        case .agent(let name)?:
            if let agent = agents.agents.first(where: { $0.name == name }) {
                ScrollView { AgentInfoView(agent: agent, directory: agents) { agents.requestAddress("@\(agent.name)") } }
            }
        case .skill(let name)?:
            if let skill = agents.skills.first(where: { $0.name == name }) {
                ScrollView { SkillInfoView(skill: skill, directory: agents) { agents.requestAddress("/\(skill.name)") } }
            }
        case nil:
            Text("左で選ぶと中身が見えます").foregroundStyle(.secondary)
        }
    }
}
