import AgentFiles
import SwiftUI

/// The ライブラリ window: the child agents, skills, procedures, command-line tools and MCP servers,
/// with what each one is. The list on the left shows the listed agents and skills (常時) first and
/// folds the rest under "ほか n", lists every procedure, tool and server (the model never picks one
/// of those from a list, so none is listed), finds any by name or description, and ends each kind
/// with its unusable files and its folder button; the detail on the right shows the selected one
/// (AgentInfoView, SkillInfoView, ProcedureInfoView, ToolInfoView, ServerInfoView), where 常時 is
/// switched or a procedure is run.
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
                    let problems = agents.problems.filter(\.isAboutAgent)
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
                Section {
                    ForEach(agents.procedures(matching: filter), id: \.name) { procedure in
                        ProcedureLibraryRow(procedure: procedure).tag(LibraryItem.procedure(procedure.name))
                    }
                    let problems = agents.problems.filter(\.isAboutProcedure)
                    if !problems.isEmpty {
                        DefinitionProblemsRow(problems: problems)
                    }
                    DefinitionsButton(
                        title: "定型処理のフォルダを開く…", folder: Definitions.proceduresFolder(in: agents.folder),
                        help: "自分の定型処理を置くフォルダ（Procedures/<名前>.md）を Finder で開く。新しい会話から使われる")
                } header: {
                    Text("定型処理  \(agents.procedures.count)")
                }
                Section {
                    ForEach(agents.tools(matching: filter)) { tool in
                        ToolLibraryRow(tool: tool).tag(LibraryItem.tool(tool.name))
                    }
                    let problems = agents.problems.filter(\.isAboutTool)
                    if !problems.isEmpty {
                        DefinitionProblemsRow(problems: problems)
                    }
                    DefinitionsButton(
                        title: "ツールのフォルダを開く…", folder: Definitions.toolsFolder(in: agents.folder),
                        help: "自分のツールを置くフォルダ（Tools/<名前>.md）を Finder で開く。新しい会話から使われる")
                } header: {
                    Text("ツール  \(agents.tools.count)")
                }
                Section {
                    ForEach(agents.servers(matching: filter)) { server in
                        ServerLibraryRow(server: server).tag(LibraryItem.server(server.name))
                    }
                    let problems = agents.problems.filter(\.isAboutServer)
                    if !problems.isEmpty {
                        DefinitionProblemsRow(problems: problems)
                    }
                    DefinitionsButton(
                        title: "MCP のフォルダを開く…", folder: Definitions.serversFolder(in: agents.folder),
                        help: "自分の MCP サーバーを置くフォルダ（MCP/<名前>.md）を Finder で開く。新しい会話から使われる")
                } header: {
                    Text("MCP  \(agents.servers.count)")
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
        case .procedure(let name)?:
            if let procedure = agents.procedures.first(where: { $0.name == name }) {
                // Its own identity per procedure, so the form's values start over for another one.
                ScrollView { ProcedureInfoView(procedure: procedure, directory: agents) { agents.requestProcedure(procedure, inputs: $0) } }
                    .id(procedure.name)
            }
        case .tool(let name)?:
            if let tool = agents.tools.first(where: { $0.name == name }) {
                ScrollView { ToolInfoView(tool: tool, directory: agents) }
            }
        case .server(let name)?:
            if let server = agents.servers.first(where: { $0.name == name }) {
                ScrollView { ServerInfoView(server: server, directory: agents) }
            }
        case nil:
            Text("左で選ぶと中身が見えます").foregroundStyle(.secondary)
        }
    }
}
