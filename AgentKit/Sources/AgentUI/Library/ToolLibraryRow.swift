import AgentFiles
import SwiftUI

/// One command-line tool in the ライブラリ list: its name and what it does. No 常時 mark: a tool is
/// a child's to have (by name in its `tools`), never the parent's to choose, so there is no list of
/// the parent's to be on.
struct ToolLibraryRow: View {
    let tool: ToolDefinition

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 1) {
                Text(tool.name).fontWeight(.medium)
                Text(tool.description).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
        } icon: {
            Image(systemName: DefinitionKind.tool.symbol).foregroundStyle(.secondary)
        }
    }
}
