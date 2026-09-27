import SwiftUI

/// A name in a definition's details or the overview that opens its item in the ライブラリ window
/// when it has one (an agent, a skill, a procedure, a Tools/ file, or the MCP server that offers
/// a tool; AgentDirectory says which); a name with no page of its own (the parent's tools such as
/// read_file, アシスタント) is plain text. Takes the font around it.
struct NameLink: View {
    let name: String
    let item: LibraryItem?
    let select: (LibraryItem) -> Void

    var body: some View {
        if let item {
            Button(name) { select(item) }
                .buttonStyle(.plain)
                .foregroundStyle(Color.accentColor)
                .pointerStyle(.link)
                .help("この項目を開く")
        } else {
            Text(name)
        }
    }
}
