import AgentFiles
import SwiftUI

/// One kind's section of the ライブラリ list: the header with the kind's title and its 新しい
/// button, the rows (given: the definitions of that kind), the files of that kind that could not
/// be used, and the button that opens the kind's folder in the person's definitions folder.
struct LibrarySection<Rows: View>: View {
    let kind: DefinitionKind
    /// The header's words: the kind with its counts ("スキル  145（常時 10）").
    let title: String
    /// Every unusable file; the section shows those of its kind.
    let problems: [DefinitionProblem]
    /// The person's definitions folder, where the kind's folder is.
    let folder: URL
    let onNew: () -> Void
    @ViewBuilder let rows: () -> Rows

    var body: some View {
        Section {
            rows()
            let problems = problems.filter { $0.kind == kind }
            if !problems.isEmpty {
                DefinitionProblemsRow(problems: problems)
            }
            DefinitionsButton(title: kind.folderButtonTitle, folder: kind.folder(in: folder), help: kind.folderHelp)
        } header: {
            LibraryHeader(title: title, onNew: onNew)
        }
    }
}
