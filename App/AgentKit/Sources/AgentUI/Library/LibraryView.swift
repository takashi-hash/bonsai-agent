public import AgentFiles
public import SwiftUI

/// The ライブラリ window: the child agents, skills, procedures, command-line tools and MCP servers,
/// with what each one is. The list on the left has one row per definition, the same for every kind
/// (LibraryRow); it shows the listed agents and skills (常時) first and folds the rest under
/// "ほか n" (FoldedRows), lists every procedure, tool and server (the model never picks one of
/// those from a list, so none is listed), finds any by name or description, and ends each kind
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
                LibrarySection(kind: .agent, total: agents.agents.count, listed: agents.listedAgents.count, directory: agents, creating: $creating) {
                    rows(
                        FoldedRows(listed: agents.listedAgents, others: agents.otherAgents, matches: isFiltering ? agents.agents(matching: filter) : nil),
                        definition: \.definition, showsOthers: $showsOtherAgents)
                }
                LibrarySection(kind: .skill, total: agents.skills.count, listed: agents.listedSkills.count, directory: agents, creating: $creating) {
                    rows(
                        FoldedRows(listed: agents.listedSkills, others: agents.otherSkills, matches: isFiltering ? agents.skills(matching: filter) : nil),
                        definition: \.definition, showsOthers: $showsOtherSkills)
                }
                LibrarySection(kind: .procedure, total: agents.procedures.count, directory: agents, creating: $creating) {
                    ForEach(agents.procedures(matching: filter), id: \.name) { row($0) }
                }
                LibrarySection(kind: .tool, total: agents.tools.count, directory: agents, creating: $creating) {
                    ForEach(agents.tools(matching: filter), id: \.name) { row($0) }
                }
                LibrarySection(kind: .server, total: agents.servers.count, directory: agents, creating: $creating) {
                    ForEach(agents.servers(matching: filter)) { row($0.definition, mark: $0.problem == nil ? nil : .problem) }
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

    private var isFiltering: Bool { !filter.isEmpty }

    /// One definition's row, tagged with its item so the list can select it.
    private func row(_ definition: some DefinitionFile, mark: LibraryRow.Mark? = nil) -> some View {
        LibraryRow(definition, mark: mark).tag(LibraryItem(definition))
    }

    /// The rows of a kind the parent's list shows some of, as FoldedRows arranges them: the shown
    /// ones, then "ほか n" and, once that is opened, the ones it folds.
    @ViewBuilder private func rows<Entry: Identifiable>(
        _ rows: FoldedRows<Entry>, definition: KeyPath<Entry, some DefinitionFile>, showsOthers: Binding<Bool>
    ) -> some View {
        ForEach(rows.shown) { shown in
            row(shown.entry[keyPath: definition], mark: shown.isTagged ? .listed : nil)
        }
        if !rows.folded.isEmpty {
            FoldRow(count: rows.folded.count, isExpanded: showsOthers)
            if showsOthers.wrappedValue {
                ForEach(rows.folded) { row($0[keyPath: definition]) }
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
