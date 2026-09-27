import AgentFiles
import SwiftUI

/// One procedure in the ライブラリ list: its name and what it makes. No 常時 mark: the model never
/// starts a procedure, so there is no list of the parent's to be on.
struct ProcedureLibraryRow: View {
    let procedure: ProcedureDefinition

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 1) {
                Text(procedure.name).fontWeight(.medium)
                Text(procedure.description).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
        } icon: {
            Image(systemName: DefinitionKind.procedure.symbol).foregroundStyle(.secondary)
        }
    }
}
