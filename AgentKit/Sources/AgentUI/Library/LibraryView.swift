import AgentFiles
import SwiftUI

/// The ライブラリ window: the child agents, skills, procedures, command-line tools and MCP servers,
/// with what each one is. The list on the left shows the listed agents and skills (常時) first and
/// folds the rest under "ほか n", lists every procedure, tool and server (the model never picks one
/// of those from a list, so none is listed), finds any by name or description, and ends each kind
/// with its unusable files and its folder button (LibrarySection); the detail on the right shows
/// the selected one (AgentInfoView, SkillInfoView, ProcedureInfoView, ToolInfoView,
/// ServerInfoView), where 常時 is switched or a procedure is run.
public struct LibraryView: View {
    let agents: AgentDirectory
    /// Where an address or a procedure the person chose here is left for the chat.
    let requests: ChatRequests
    @State private var selection: LibraryItem?
    @State private var filter = ""
    /// The kind a new definition is being made for (the sheet), when one is.
    @State private var creating: DefinitionKind?
    @AppStorage("library.agents.others") private var showsOtherAgents = false
    @AppStorage("library.skills.others") private var showsOtherSkills = false

    public init(agents: AgentDirectory, requests: ChatRequests) {
        self.agents = agents
        self.requests = requests
    }

    public var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                LibrarySection(
                    kind: .agent, title: Self.title("エージェント", total: agents.agents.count, listed: agents.listedAgents.count),
                    problems: agents.problems, folder: agents.folder, onNew: { startNew(.agent) }
                ) {
                    agentRows
                }
                LibrarySection(
                    kind: .skill, title: Self.title("スキル", total: agents.skills.count, listed: agents.listedSkills.count),
                    problems: agents.problems, folder: agents.folder, onNew: { startNew(.skill) }
                ) {
                    skillRows
                }
                LibrarySection(
                    kind: .procedure, title: "定型処理  \(agents.procedures.count)", problems: agents.problems, folder: agents.folder,
                    onNew: { startNew(.procedure) }
                ) {
                    ForEach(agents.procedures(matching: filter), id: \.name) { procedure in
                        ProcedureLibraryRow(procedure: procedure).tag(LibraryItem(kind: .procedure, name: procedure.name))
                    }
                }
                LibrarySection(
                    kind: .tool, title: "ツール  \(agents.tools.count)", problems: agents.problems, folder: agents.folder,
                    onNew: { startNew(.tool) }
                ) {
                    ForEach(agents.tools(matching: filter), id: \.name) { tool in
                        ToolLibraryRow(tool: tool).tag(LibraryItem(kind: .tool, name: tool.name))
                    }
                }
                LibrarySection(
                    kind: .server, title: "MCP  \(agents.servers.count)", problems: agents.problems, folder: agents.folder,
                    onNew: { startNew(.server) }
                ) {
                    ForEach(agents.servers(matching: filter)) { server in
                        ServerLibraryRow(server: server).tag(LibraryItem(kind: .server, name: server.name))
                    }
                }
            }
            .listStyle(.sidebar)
            .listItemTint(.monochrome)
            .labelStyle(SidebarLabelStyle())
            .searchable(text: $filter, placement: .sidebar, prompt: "名前や説明で絞り込む")
            .safeAreaInset(edge: .bottom, spacing: 0) { ReloadBar(directory: agents) }
            .navigationSplitViewColumnWidth(min: 240, ideal: 280, max: 400)
        } detail: {
            detail
        }
        .navigationTitle("ライブラリ")
        .frame(minWidth: 760, minHeight: 480)
        .sheet(item: $creating) { kind in
            NewDefinitionSheet(kind: kind, directory: agents) { selection = $0 }
        }
    }

    private func startNew(_ kind: DefinitionKind) {
        creating = kind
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
                AgentRow(agent: agent, isTagged: tagged).tag(LibraryItem(kind: .agent, name: agent.name))
            }
            if tagged {
                FoldRow(count: others.count, isExpanded: $showsOtherAgents)
                if showsOtherAgents {
                    ForEach(others) { agent in
                        AgentRow(agent: agent, isTagged: false).tag(LibraryItem(kind: .agent, name: agent.name))
                    }
                }
            }
        } else {
            ForEach(agents.agents(matching: filter)) { agent in
                AgentRow(agent: agent, isTagged: tagged && agents.isListed(agent)).tag(LibraryItem(kind: .agent, name: agent.name))
            }
        }
    }

    @ViewBuilder private var skillRows: some View {
        let others = agents.otherSkills
        let tagged = !others.isEmpty
        if filter.isEmpty {
            ForEach(agents.listedSkills) { skill in
                SkillRow(skill: skill, isTagged: tagged).tag(LibraryItem(kind: .skill, name: skill.name))
            }
            if tagged {
                FoldRow(count: others.count, isExpanded: $showsOtherSkills)
                if showsOtherSkills {
                    ForEach(others) { skill in
                        SkillRow(skill: skill, isTagged: false).tag(LibraryItem(kind: .skill, name: skill.name))
                    }
                }
            }
        } else {
            ForEach(agents.skills(matching: filter)) { skill in
                SkillRow(skill: skill, isTagged: tagged && agents.isListed(skill)).tag(LibraryItem(kind: .skill, name: skill.name))
            }
        }
    }

    @ViewBuilder private var detail: some View {
        switch selection?.kind {
        case .agent?:
            if let agent = agents.agents.first(where: { $0.name == selection?.name }) {
                ScrollView {
                    AgentInfoView(agent: agent, directory: agents, select: { selection = $0 }) { requests.requestAddress("@\(agent.name)") }
                }
            }
        case .skill?:
            if let skill = agents.skills.first(where: { $0.name == selection?.name }) {
                ScrollView {
                    SkillInfoView(skill: skill, directory: agents, select: { selection = $0 }) { requests.requestAddress($0) }
                }
            }
        case .procedure?:
            if let procedure = agents.procedures.first(where: { $0.name == selection?.name }) {
                // Its own identity per procedure, so the form's values start over for another one.
                ScrollView { ProcedureInfoView(procedure: procedure, directory: agents) { requests.requestProcedure(procedure, inputs: $0) } }
                    .id(procedure.name)
            }
        case .tool?:
            if let tool = agents.tools.first(where: { $0.name == selection?.name }) {
                ScrollView { ToolInfoView(tool: tool, directory: agents, select: { selection = $0 }) }
            }
        case .server?:
            if let server = agents.servers.first(where: { $0.name == selection?.name }) {
                ScrollView { ServerInfoView(server: server, directory: agents, select: { selection = $0 }) }
            }
        case nil:
            ScrollView { LibraryOverview(directory: agents) { selection = $0 } }
        }
    }
}
