import SwiftUI

/// Names the main working folder (and how many more there are) and opens the list of them
/// (WorkingFolderPanel). In the toolbar, and in a smaller form above the composer, so where new
/// files go is always in sight.
struct WorkingFolderButton: View {
    let folders: WorkingFolderList
    var isCompact = false
    @State private var showsPanel = false

    private var title: String {
        let main = folders.folders[0].lastPathComponent
        return folders.folders.count > 1 ? "\(main) ほか \(folders.folders.count - 1)" : main
    }

    var body: some View {
        Button {
            showsPanel = true
        } label: {
            Label(title, systemImage: "folder")
        }
        .help("作業フォルダ（メインは \(folders.folders[0].lastPathComponent)）。クリックで一覧")
        .popover(isPresented: $showsPanel, arrowEdge: isCompact ? .top : .bottom) {
            WorkingFolderPanel(folders: folders)
        }
        .modifier(CompactStyle(isCompact: isCompact))
    }

    /// Above the composer: a small, quiet button.
    private struct CompactStyle: ViewModifier {
        let isCompact: Bool

        func body(content: Content) -> some View {
            if isCompact {
                content.buttonStyle(.plain).font(.caption).foregroundStyle(.secondary)
            } else {
                content.labelStyle(.titleAndIcon)  // the toolbar would show the icon alone
            }
        }
    }
}
