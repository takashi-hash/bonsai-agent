import AgentFiles
import SwiftUI

/// The form for a new child agent (`Agents/<name>.md`). Besides the name and when to ask it: the
/// tools it may use (one or more of the names a child can have), the skills it may read (only
/// those whose tools it has: one needing a tool it lacks would keep the file from loading, so
/// unchecking a tool drops such skills), and its instructions.
struct NewAgentForm: View {
    let directory: AgentDirectory
    let onCreated: (LibraryItem) -> Void
    @State private var tools: Set<String> = []
    @State private var skills: Set<String> = []
    @State private var instructions = "日本語で簡潔に答える。"

    var body: some View {
        DefinitionForm(directory: directory, make: definition, onCreated: onCreated) {
            FormRow(label: "ツール", hint: "1 つ以上") {
                NameChecklist(items: directory.availableTools.map { NameChecklist.Item(name: $0) }, selection: $tools)
            }
            FormRow(label: "スキル", hint: "使うツールを全部持つものだけ読める") {
                NameChecklist(items: skillItems, selection: $skills)
            }
            FormRow(label: "指示文", hint: "子の会話の最初に読まれる", count: (instructions, DefinitionLimits.instructionsCharacters)) {
                FormTextEditor(text: $instructions, height: 100)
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

    private func definition(name: String, description: String, file: URL) -> AgentDefinition {
        AgentDefinition(
            name: name, description: description, tools: directory.availableTools.filter(tools.contains),
            skills: directory.skills.map(\.name).filter(skills.contains),
            instructions: instructions.trimmingCharacters(in: .whitespacesAndNewlines), file: file)
    }
}
