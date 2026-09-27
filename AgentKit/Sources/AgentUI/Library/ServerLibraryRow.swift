import AgentFiles
import SwiftUI

/// One MCP server in the ライブラリ list: its name and what it offers, with a warning mark when it
/// could not be started or asked for its tools (the detail says why). No 常時 mark: its tools are a
/// child's to have, never the parent's to choose.
struct ServerLibraryRow: View {
    let server: AgentDirectory.Server

    var body: some View {
        Label {
            HStack(spacing: 6) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(server.name).fontWeight(.medium)
                    Text(server.definition.description).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 0)
                if server.problem != nil {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                        .help("起動できなかったか、ツールの一覧を取れなかった。選ぶと理由が見える")
                }
            }
        } icon: {
            Image(systemName: DefinitionKind.server.symbol).foregroundStyle(.secondary)
        }
    }
}
