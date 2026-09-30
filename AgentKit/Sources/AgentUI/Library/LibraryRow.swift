import AgentFiles
import SwiftUI

/// One definition in the ライブラリ list, the same for every kind: the kind's symbol, the name as
/// the window shows it ("@name" for an agent) and the description in one line, with a mark at the
/// end when there is something to say about this one.
struct LibraryRow: View {
    /// What a row says at its end.
    enum Mark {
        /// 常時: the parent's list shows it (an agent or a skill), so the model can pick it itself.
        case listed
        /// An MCP server that could not be started or asked for its tools; its details say why.
        case problem
    }

    let kind: DefinitionKind
    let name: String
    let description: String
    let mark: Mark?

    init(_ definition: some DefinitionFile, mark: Mark? = nil) {
        kind = type(of: definition).kind
        name = definition.name
        description = definition.description
        self.mark = mark
    }

    var body: some View {
        Label {
            HStack(spacing: 6) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(kind.shownName(name)).fontWeight(.medium)
                    Text(description).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 0)
                switch mark {
                case .listed?:
                    if let help = kind.listedHelp {
                        SidebarBadge(text: "常時", help: help)
                    }
                case .problem?:
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                        .help("起動できなかったか、ツールの一覧を取れなかった。選ぶと理由が見える")
                case nil:
                    EmptyView()
                }
            }
        } icon: {
            Image(systemName: kind.symbol).foregroundStyle(.secondary)
        }
    }
}
