import AgentFiles
import SwiftUI

/// What a procedure is, the detail of the ライブラリ window: its kind, what it makes, its inputs as
/// a small form with the defaults filled in, its steps in order, where its file is, and the button
/// that runs it with the values in the form. Only the person starts a run: here, or by typing
/// "/name" alone in the chat (with the defaults).
struct ProcedureInfoView: View {
    let procedure: ProcedureDefinition
    let directory: AgentDirectory
    /// Called with the input values to run with (a cleared field means its default).
    let onRun: ([String: String]) -> Void
    @State private var values: [String: String]

    init(procedure: ProcedureDefinition, directory: AgentDirectory, onRun: @escaping ([String: String]) -> Void) {
        self.procedure = procedure
        self.directory = directory
        self.onRun = onRun
        _values = State(initialValue: Dictionary(uniqueKeysWithValues: procedure.inputs.map { ($0.key, $0.defaultValue) }))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            InfoHeader(kind: .procedure, name: procedure.name, description: procedure.description)
            Divider()
            InfoRow(label: "入力") {
                if procedure.inputs.isEmpty {
                    Text("なし").font(.callout)
                } else {
                    Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 8, verticalSpacing: 6) {
                        ForEach(procedure.inputs, id: \.key) { input in
                            GridRow {
                                Text(input.key).font(.callout.monospaced()).gridColumnAlignment(.trailing)
                                TextField(input.defaultValue, text: binding(for: input.key))
                                    .textFieldStyle(.roundedBorder)
                                    .font(.callout)
                            }
                        }
                    }
                }
            }
            InfoRow(label: "手順") {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(Array(procedure.steps.enumerated()), id: \.offset) { index, step in
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text("\(index + 1). \(step.title)").font(.callout.weight(.medium))
                            Text(step.detail).font(.callout).foregroundStyle(.secondary).textSelection(.enabled)
                        }
                    }
                }
            }
            DefinitionFileRow(file: procedure.file, directory: directory)
            Divider()
            HStack(spacing: 12) {
                Button("実行", systemImage: "play.fill") { onRun(values.filter { !$0.value.isEmpty }) }
                    .help("この値で今すぐ実行する。進み具合は会話に出る")
                Text("入力欄に /\(procedure.name) と打っても実行できる（既定の値で）").font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(24)
        .frame(maxWidth: 560, alignment: .leading)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func binding(for key: String) -> Binding<String> {
        Binding(get: { values[key] ?? "" }, set: { values[key] = $0 })
    }
}
