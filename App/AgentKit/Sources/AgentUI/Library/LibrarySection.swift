import AgentFiles
import SwiftUI

/// One kind's section of the ライブラリ list: the header with the kind's title (its counts) and
/// its 新しい button, the rows (given: the definitions of that kind), the files of that kind that
/// could not be used, and the button that opens the kind's folder in the person's definitions
/// folder.
struct LibrarySection<Rows: View>: View {
    let kind: DefinitionKind
    /// How many definitions of the kind there are.
    let total: Int
    /// How many of them the parent's list shows; nil for a kind the model never picks from a list.
    var listed: Int?
    /// Its unusable files and the person's definitions folder are shown from here.
    let directory: AgentDirectory
    /// Set to the kind when its 新しい is pressed (the window then shows the kind's form).
    @Binding var creating: DefinitionKind?
    @ViewBuilder let rows: () -> Rows

    var body: some View {
        Section {
            rows()
            let problems = directory.problems.filter { $0.kind == kind }
            if !problems.isEmpty {
                DefinitionProblemsRow(problems: problems)
            }
            DefinitionsButton(title: kind.folderButtonTitle, folder: kind.folder(in: directory.folder), help: kind.folderHelp)
        } header: {
            LibraryHeader(title: kind.sectionTitle(total: total, listed: listed)) { creating = kind }
        }
    }
}
