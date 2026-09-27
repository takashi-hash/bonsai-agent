import AgentFiles
import SwiftUI

/// The form for a new child agent (`Agents/<name>.md`): its name, when to ask it, the tools it may
/// use (one or more of the names a child can have), the skills it may read (only those whose tools
/// it has: one needing a tool it lacks would keep the file from loading, so unchecking a tool
/// drops such skills), and its instructions.
struct NewAgentForm: View {
    let directory: AgentDirectory
    let onCreated: (LibraryItem) -> Void
    @State private var name = ""
    @State private var description = ""
    @State private var tools: Set<String> = []
    @State private var skills: Set<String> = []
    @State private var instructions = "日本語で簡潔に答える。"

    /// DefinitionLimits' numbers (not public); the check says them in words when one is passed.

    var body: some View {
        DefinitionForm(kind: .agent, onCreate: create, onCreated: onCreated) {
            VStack(alignment: .leading, spacing: 10) {
                InfoRow(label: "名前") {
                    VStack(alignment: .leading, spacing: 3) {
                        TextField("terms", text: $name).textFieldStyle(.roundedBorder).font(.callout.monospaced())
                        Text("英小文字・数字・- で 32 字まで。@名前 で頼む").font(.caption).foregroundStyle(.secondary)
                    }
                }
                InfoRow(label: "説明") {
                    VStack(alignment: .leading, spacing: 3) {
                        TextField("略語や用語を調べるとき", text: $description).textFieldStyle(.roundedBorder).font(.callout)
                        HStack {
                            Text("いつ頼むか。親の一覧の 1 行").font(.caption).foregroundStyle(.secondary)
                            Spacer(minLength: 0)
                            CharacterCount(text: description, limit: DefinitionLimits.descriptionCharacters)
                        }
                    }
                }
                InfoRow(label: "ツール") {
                    VStack(alignment: .leading, spacing: 3) {
                        NameChecklist(items: directory.availableTools.map { NameChecklist.Item(name: $0) }, selection: $tools)
                        Text("1 つ以上").font(.caption).foregroundStyle(.secondary)
                    }
                }
                InfoRow(label: "スキル") {
                    VStack(alignment: .leading, spacing: 3) {
                        NameChecklist(items: skillItems, selection: $skills)
                        Text("使うツールを全部持つものだけ読める").font(.caption).foregroundStyle(.secondary)
                    }
                }
                InfoRow(label: "指示文") {
                    VStack(alignment: .leading, spacing: 3) {
                        TextEditor(text: $instructions)
                            .font(.callout)
                            .frame(height: 100)
                            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Theme.hairline))
                        HStack {
                            Text("子の会話の最初に読まれる").font(.caption).foregroundStyle(.secondary)
                            Spacer(minLength: 0)
                            CharacterCount(text: instructions, limit: DefinitionLimits.instructionsCharacters)
                        }
                    }
                }
            }
        }
        .onChange(of: tools) {
            skills = skills.filter { name in directory.skills.contains { $0.name == name && canRead($0) } }
        }
    }

    private var skillItems: [NameChecklist.Item] {
        directory.skills.map { skill in
            let missing = skill.definition.toolsMissing(from: Array(tools))
            return NameChecklist.Item(
                name: skill.name, isEnabled: missing.isEmpty,
                help: missing.isEmpty ? skill.definition.description : "使うツール \(missing.joined(separator: ", ")) を持っていないので読めない")
        }
    }

    private func canRead(_ skill: AgentDirectory.Skill) -> Bool {
        skill.definition.toolsMissing(from: Array(tools)).isEmpty
    }

    private func create() async throws -> LibraryItem {
        let name = name.trimmingCharacters(in: .whitespaces)
        let definition = AgentDefinition(
            name: name, description: description.trimmingCharacters(in: .whitespaces),
            tools: directory.availableTools.filter(tools.contains), skills: directory.skills.map(\.name).filter(skills.contains),
            instructions: instructions.trimmingCharacters(in: .whitespacesAndNewlines),
            file: DefinitionKind.agent.file(named: name, in: directory.folder))
        try await directory.create(definition)
        return LibraryItem(kind: .agent, name: definition.name)
    }
}
