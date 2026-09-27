import SwiftUI

/// The names of one kind in a definition's details (an agent's tools or skills, a skill's readers,
/// a tool's users), wrapped as text is, each one a link to its item where it has one (NameLink);
/// a word instead while there are none. Takes the font around it.
struct NameList: View {
    /// Each name as it is shown ("@web" for an agent), with where it leads; nil for one with no
    /// page of its own.
    let names: [(name: String, item: LibraryItem?)]
    /// What to say while `names` is empty.
    let empty: String
    let select: (LibraryItem) -> Void

    var body: some View {
        if names.isEmpty {
            Text(empty)
        } else {
            WrapLayout {
                ForEach(Array(names.enumerated()), id: \.offset) { _, link in
                    NameLink(name: link.name, item: link.item, select: select)
                }
            }
        }
    }
}
