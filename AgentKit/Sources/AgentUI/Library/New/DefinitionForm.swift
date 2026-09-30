import AgentFiles
import SwiftUI

/// What the five "new definition" forms share, in the sheet: the kind's title, the two fields
/// every kind has (the name and the description, with the kind's words), the kind's own fields
/// (given), the reason the last 作成 failed (what to fix, from the check or the writer), and the
/// two buttons. 作成 has `make` build the definition from the fields (the name and the description
/// trimmed, and the file's place for that name, are handed to it), then the directory checks and
/// writes it; while that runs the buttons are off; when it is done the new item goes to
/// `onCreated` and the sheet closes; when something throws, its words stay under the fields.
struct DefinitionForm<Definition: DefinitionFile, Fields: View>: View {
    let directory: AgentDirectory
    /// Builds the definition; throws with the words to show when a field cannot be read.
    let make: @MainActor (_ name: String, _ description: String, _ file: URL) throws -> Definition
    let onCreated: (LibraryItem) -> Void
    @ViewBuilder let fields: () -> Fields
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var description = ""
    @State private var isCreating = false
    @State private var failure: String?

    private var kind: DefinitionKind { Definition.kind }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(kind.formTitle).font(.title3.weight(.semibold))
            VStack(alignment: .leading, spacing: 10) {
                FormRow(label: "名前", hint: "英小文字・数字・- で \(DefinitionLimits.nameCharacters) 字まで。\(kind.nameUse)") {
                    TextField(kind.nameExample, text: $name).textFieldStyle(.roundedBorder).font(.callout.monospaced())
                }
                FormRow(label: "説明", hint: kind.descriptionHint, count: (description, DefinitionLimits.descriptionCharacters)) {
                    TextField(kind.descriptionExample, text: $description).textFieldStyle(.roundedBorder).font(.callout)
                }
                fields()
            }
            if let failure {
                Text(failure).font(.caption).foregroundStyle(.red).textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            HStack(spacing: 10) {
                Spacer(minLength: 0)
                if isCreating {
                    ProgressView().controlSize(.small)
                }
                Button("キャンセル") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("作成") { create() }.keyboardShortcut(.defaultAction).buttonStyle(.borderedProminent)
            }
            .disabled(isCreating)
        }
        .padding(24)
        .frame(width: 520)
    }

    private func create() {
        isCreating = true
        failure = nil
        Task {
            do {
                let name = name.trimmingCharacters(in: .whitespaces)
                let definition = try make(
                    name, description.trimmingCharacters(in: .whitespaces), kind.file(named: name, in: directory.folder))
                try await directory.create(definition)
                onCreated(LibraryItem(definition))
                dismiss()
            } catch {
                failure = "\(error)"
            }
            isCreating = false
        }
    }
}
