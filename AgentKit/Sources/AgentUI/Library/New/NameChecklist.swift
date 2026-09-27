import SwiftUI

/// Names to pick from, as checkboxes in columns (a long list scrolls): the tools a child agent
/// may have, or the skills it may read. One that cannot be picked is off, with the reason on hover.
struct NameChecklist: View {
    struct Item: Identifiable {
        let name: String
        var isEnabled = true
        /// On hover: what it is, or why it cannot be picked.
        var help = ""
        var id: String { name }
    }

    let items: [Item]
    @Binding var selection: Set<String>

    /// Two columns fit the form; the list shows up to this many rows before it scrolls.
    static let shownRows = 5
    static let rowHeight: CGFloat = 22

    var body: some View {
        if items.isEmpty {
            Text("なし").font(.callout)
        } else {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 170), alignment: .leading)], alignment: .leading, spacing: 4) {
                    ForEach(items) { item in
                        Toggle(item.name, isOn: binding(for: item.name))
                            .toggleStyle(.checkbox)
                            .disabled(!item.isEnabled)
                            .help(item.help)
                    }
                }
                .font(.callout.monospaced())
            }
            // A scroll view in a sheet has no height of its own: give it the rows it shows.
            .frame(height: CGFloat(min(Self.shownRows, (items.count + 1) / 2)) * Self.rowHeight + 4)
        }
    }

    private func binding(for name: String) -> Binding<Bool> {
        Binding(
            get: { selection.contains(name) },
            set: { if $0 { selection.insert(name) } else { selection.remove(name) } })
    }
}
