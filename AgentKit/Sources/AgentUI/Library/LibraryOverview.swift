import AgentFiles
import SwiftUI

/// What the detail shows while nothing is selected: how the kinds combine (the three rules), and
/// the wiring the definitions make now, one line per link — each procedure to the child it asks
/// (or モデルだけ) and that child's tools, the assistant to each child with its tools and skills.
/// Every name is a link to its item (NameLink), so the window can be walked from here.
struct LibraryOverview: View {
    let directory: AgentDirectory
    let select: (LibraryItem) -> Void

    private var hasDefinitions: Bool {
        !(directory.agents.isEmpty && directory.skills.isEmpty && directory.procedures.isEmpty && directory.tools.isEmpty
            && directory.servers.isEmpty)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("組み合わせ方").font(.title3.weight(.semibold))
            HStack(alignment: .top, spacing: 8) {
                Rule(symbol: DefinitionKind.agent.symbol, title: "親 → 子", text: "アシスタントが ask_agent で頼み、報告だけを受け取る。人は @名前 で直接頼める")
                Rule(symbol: "wrench.and.screwdriver", title: "子 → 道具", text: "子の tools: にツールと MCP のツールの名前、skills: にスキルの名前を書く")
                Rule(symbol: DefinitionKind.procedure.symbol, title: "定型処理 → 子", text: "「子に頼む: @名前 頼む文」の段で、その子に調べさせる")
            }
            .fixedSize(horizontal: false, vertical: true)
            Text("今の配線").font(.title3.weight(.semibold)).padding(.top, 14)
            if !hasDefinitions {
                Text("まだ定義がありません。各節の「新しい」から作れます").font(.callout).foregroundStyle(.secondary)
            } else if directory.procedures.isEmpty && directory.agents.isEmpty {
                Text("定型処理とエージェントがまだないので、つながりはありません").font(.callout).foregroundStyle(.secondary)
            } else {
                Text("定義でできている組み合わせ。名前を押すとその項目が開く").font(.caption).foregroundStyle(.secondary)
                ForEach(directory.procedures, id: \.name) { procedure in
                    let from = (name: "/\(procedure.name)", item: LibraryItem(kind: .procedure, name: procedure.name))
                    let children = Self.children(of: procedure)
                    if children.isEmpty {
                        Wire(from: from, to: ("モデルだけ", nil), directory: directory, select: select)
                    }
                    ForEach(children, id: \.self) { child in
                        // A procedure naming a child that does not exist is not read, but the agent can be gone since.
                        Wire(
                            from: from, to: ("@\(child)", directory.item(for: child, kind: .agent)),
                            tools: directory.agents.first { $0.name == child }?.definition.tools ?? [], directory: directory, select: select)
                    }
                }
                ForEach(directory.agents) { agent in
                    Wire(
                        from: ("アシスタント", nil), to: ("@\(agent.name)", LibraryItem(kind: .agent, name: agent.name)),
                        tools: agent.definition.tools, skills: agent.skills.map(\.name), directory: directory, select: select)
                }
            }
        }
        .infoPage()
    }

    /// The children a procedure's 子に頼む steps name, each once, in step order.
    private static func children(of procedure: ProcedureDefinition) -> [String] {
        var names: [String] = []
        for case .askAgent(let name, _) in procedure.steps where !names.contains(name) {
            names.append(name)
        }
        return names
    }

    /// One of the three rules: which kind asks which, and how the file says so.
    private struct Rule: View {
        let symbol: String
        let title: String
        let text: String

        var body: some View {
            VStack(alignment: .leading, spacing: 4) {
                Label(title, systemImage: symbol).font(.callout.weight(.medium))
                Text(text).font(.caption).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Theme.panel, in: .rect(cornerRadius: 12))
        }
    }

    /// One line of the wiring: who asks, an arrow, whom, and after another arrow what that one
    /// works with (its tools, then its skills). A name with a page is a link.
    private struct Wire: View {
        let from: (name: String, item: LibraryItem?)
        let to: (name: String, item: LibraryItem?)
        var tools: [String] = []
        var skills: [String] = []
        let directory: AgentDirectory
        let select: (LibraryItem) -> Void

        var body: some View {
            WrapLayout {
                NameLink(name: from.name, item: from.item, select: select)
                arrow
                NameLink(name: to.name, item: to.item, select: select)
                if !tools.isEmpty {
                    arrow
                    ForEach(Array(tools.enumerated()), id: \.offset) { _, tool in
                        NameLink(name: tool, item: directory.item(forTool: tool), select: select).font(.callout.monospaced())
                    }
                }
                if !skills.isEmpty {
                    Text("スキル").font(.caption).foregroundStyle(.secondary).padding(.leading, 4)
                    ForEach(Array(skills.enumerated()), id: \.offset) { _, skill in
                        NameLink(name: skill, item: directory.item(for: skill, kind: .skill), select: select).font(.callout.monospaced())
                    }
                }
            }
            .font(.callout)
        }

        private var arrow: some View {
            Text("→").foregroundStyle(.secondary)
        }
    }
}
