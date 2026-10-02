import AgentFiles
import SwiftUI

/// The form for a new skill (`Skills/<name>/SKILL.md`). Besides the name and when to read it: the
/// tools its steps use (none is fine; only an agent that has them all can read it), and the steps.
struct NewSkillForm: View {
    let directory: AgentDirectory
    let onCreated: (LibraryItem) -> Void
    @State private var tools: Set<String> = []
    @State private var steps = ""

    var body: some View {
        DefinitionForm(directory: directory, make: definition, onCreated: onCreated) {
            FormRow(label: "使うツール", hint: "手順が使うもの。これを全部持つエージェントだけが読める") {
                NameChecklist(items: directory.availableTools.map { NameChecklist.Item(name: $0) }, selection: $tools)
            }
            FormRow(label: "手順", hint: "読むたびに会話に入る", count: (steps, DefinitionLimits.stepsCharacters)) {
                FormTextEditor(text: $steps, height: 180)
            }
        }
    }

    private func definition(name: String, description: String, file: URL) -> SkillDefinition {
        SkillDefinition(
            name: name, description: description, tools: directory.availableTools.filter(tools.contains),
            steps: steps.trimmingCharacters(in: .whitespacesAndNewlines), file: file)
    }
}
