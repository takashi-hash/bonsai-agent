import AgentFiles
import SwiftUI

/// The form for a new procedure (`Procedures/<name>.md`). Besides the name and what it makes: its
/// inputs (a key and its default each), and its steps in order (ProcedureStepRow each; added,
/// moved, taken out). The order the kinds must come in is the file reader's rule, so its words
/// are shown as they are when the check finds the order wrong.
struct NewProcedureForm: View {
    let directory: AgentDirectory
    let onCreated: (LibraryItem) -> Void
    @State private var inputs: [NameValueList.Pair] = []
    @State private var steps = [ProcedureStepDraft()]

    var body: some View {
        DefinitionForm(directory: directory, make: definition, onCreated: onCreated) {
            FormRow(label: "入力", hint: "段の中の {名前} が値になる。既定値には {年月}・{日付} も使える") {
                NameValueList(pairs: $inputs, namePlaceholder: "folder", valuePlaceholder: "reports", addTitle: "入力を足す")
            }
            InfoRow(label: "段") {
                VStack(alignment: .leading, spacing: 8) {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 10) {
                            ForEach($steps) { $draft in
                                let index = steps.firstIndex { $0.id == draft.id } ?? 0
                                ProcedureStepRow(
                                    number: index + 1, draft: $draft, agents: directory.agents.map(\.name),
                                    canMoveUp: index > 0, canMoveDown: index < steps.count - 1,
                                    onMoveUp: { steps.swapAt(index, index - 1) },
                                    onMoveDown: { steps.swapAt(index, index + 1) },
                                    onRemove: { steps.removeAll { $0.id == draft.id } })
                            }
                        }
                    }
                    .frame(maxHeight: 300)
                    Button("段を足す", systemImage: "plus") { steps.append(ProcedureStepDraft()) }
                        .buttonStyle(.borderless)
                        .foregroundStyle(.secondary)
                        .font(.callout)
                    Text("上から順に進む。各段は前の段が作ったものに働く").font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }

    private func definition(name: String, description: String, file: URL) throws -> ProcedureDefinition {
        let inputs = try inputs.compactMap { try $0.trimmed("入力").map { ProcedureInput(key: $0.name, defaultValue: $0.value) } }
        return ProcedureDefinition(name: name, description: description, inputs: inputs, steps: steps.map(\.step), file: file)
    }
}
