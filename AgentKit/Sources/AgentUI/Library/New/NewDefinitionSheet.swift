import AgentFiles
import SwiftUI

/// The form for a new definition of one kind, shown as a sheet over the ライブラリ window: which
/// of the five forms, by the kind. Each form builds the definition's value from its fields; on
/// 作成 the directory checks and writes it (AgentDirectory.create) and the new item is handed to
/// `onCreated`, for the window to select.
struct NewDefinitionSheet: View {
    let kind: DefinitionKind
    let directory: AgentDirectory
    /// Called with the new item after its file was written.
    let onCreated: (LibraryItem) -> Void

    var body: some View {
        switch kind {
        case .agent: NewAgentForm(directory: directory, onCreated: onCreated)
        case .skill: NewSkillForm(directory: directory, onCreated: onCreated)
        case .procedure: NewProcedureForm(directory: directory, onCreated: onCreated)
        case .tool: NewToolForm(directory: directory, onCreated: onCreated)
        case .server: NewServerForm(directory: directory, onCreated: onCreated)
        }
    }
}
