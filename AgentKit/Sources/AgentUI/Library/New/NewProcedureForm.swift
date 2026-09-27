import AgentFiles
import SwiftUI

/// The form for a new procedure (`Procedures/<name>.md`): its name, what it makes, its inputs
/// (a key and its default each), and its steps in order (ProcedureStepRow each; added, moved,
/// taken out). The order the kinds must come in is the file reader's rule, so its words are
/// shown as they are when the check finds the order wrong.
struct NewProcedureForm: View {
    let directory: AgentDirectory
    let onCreated: (LibraryItem) -> Void
    @State private var name = ""
    @State private var description = ""
    @State private var inputs: [NameValueList.Pair] = []
    @State private var steps = [ProcedureStepDraft()]

    /// DefinitionLimits' number (not public); the check says it in words when it is passed.

    var body: some View {
        DefinitionForm(kind: .procedure, onCreate: create, onCreated: onCreated) {
            VStack(alignment: .leading, spacing: 10) {
                InfoRow(label: "名前") {
                    VStack(alignment: .leading, spacing: 3) {
                        TextField("monthly-report", text: $name).textFieldStyle(.roundedBorder).font(.callout.monospaced())
                        Text("英小文字・数字・- で 32 字まで。/名前 で実行する").font(.caption).foregroundStyle(.secondary)
                    }
                }
                InfoRow(label: "説明") {
                    VStack(alignment: .leading, spacing: 3) {
                        TextField("reports の各ファイルを要約して報告書を作る", text: $description).textFieldStyle(.roundedBorder).font(.callout)
                        HStack {
                            Text("何を作るか。ライブラリの 1 行").font(.caption).foregroundStyle(.secondary)
                            Spacer(minLength: 0)
                            CharacterCount(text: description, limit: DefinitionLimits.descriptionCharacters)
                        }
                    }
                }
                InfoRow(label: "入力") {
                    VStack(alignment: .leading, spacing: 3) {
                        NameValueList(pairs: $inputs, namePlaceholder: "folder", valuePlaceholder: "reports", addTitle: "入力を足す")
                        Text("段の中の {名前} が値になる。既定値には {年月}・{日付} も使える").font(.caption).foregroundStyle(.secondary)
                    }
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
    }

    private func create() async throws -> LibraryItem {
        let name = name.trimmingCharacters(in: .whitespaces)
        let inputs = try inputs.compactMap { try $0.trimmed("入力").map { ProcedureInput(key: $0.name, defaultValue: $0.value) } }
        let definition = ProcedureDefinition(
            name: name, description: description.trimmingCharacters(in: .whitespaces), inputs: inputs,
            steps: steps.map(\.step), file: DefinitionKind.procedure.file(named: name, in: directory.folder))
        try await directory.create(definition)
        return LibraryItem(kind: .procedure, name: definition.name)
    }
}
