import SwiftUI

/// A small word at the end of a sidebar row: メイン on the main folder, 常時 on a listed agent or skill.
struct SidebarBadge: View {
    let text: String
    let help: String

    var body: some View {
        Text(text)
            .font(.caption2)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Theme.panel, in: .capsule)
            .help(help)
    }
}
