import AgentFiles
import SwiftUI

/// The frame the five "new definition" forms share, in the sheet: the kind's title, the fields,
/// the reason the last 作成 failed (what to fix, from the check or the writer), and the two buttons.
/// 作成 runs `onCreate`; while it runs the buttons are off; when it returns, the new item goes to
/// `onCreated` and the sheet closes; when it throws, its words stay under the fields.
struct DefinitionForm<Fields: View>: View {
    let kind: DefinitionKind
    /// Builds, checks and writes the definition; throws with the words to show.
    let onCreate: @MainActor () async throws -> LibraryItem
    let onCreated: (LibraryItem) -> Void
    @ViewBuilder let fields: () -> Fields
    @Environment(\.dismiss) private var dismiss
    @State private var isCreating = false
    @State private var failure: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(kind.formTitle).font(.title3.weight(.semibold))
            fields()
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
                let item = try await onCreate()
                onCreated(item)
                dismiss()
            } catch {
                failure = "\(error)"
            }
            isCreating = false
        }
    }
}
