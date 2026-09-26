import AppKit
import SwiftUI

/// Opens one folder of the person's definitions (the agents', the skills' or the procedures') in Finder, making it
/// first if needed.
struct DefinitionsButton: View {
    let title: String
    let folder: URL
    let help: String

    var body: some View {
        Button {
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            NSWorkspace.shared.open(folder)
        } label: {
            Label(title, systemImage: "folder.badge.gearshape")
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(.secondary)
        .help(help)
    }
}
