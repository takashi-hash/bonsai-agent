import SwiftUI
import UniformTypeIdentifiers

/// The working folders, in the popover of WorkingFolderButton: each with メイン on the main one,
/// a context menu to make it main or remove it, and a button to add one.
struct WorkingFolderPanel: View {
    let folders: WorkingFolderList
    @State private var isChoosingFolder = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("作業フォルダ").font(.caption).foregroundStyle(.secondary)
            ForEach(folders.folders, id: \.self) { folder in
                FolderRow(
                    folder: folder, isMain: folder == folders.folders.first, canRemove: folders.folders.count > 1,
                    onMakeMain: { folders.makeMain(folder) }, onRemove: { folders.remove(folder) })
            }
            Divider()
            Button {
                isChoosingFolder = true
            } label: {
                Label("フォルダを追加…", systemImage: "plus").frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
        }
        .labelStyle(SidebarLabelStyle())
        .padding(12)
        .frame(width: 320, alignment: .leading)
        .fileImporter(isPresented: $isChoosingFolder, allowedContentTypes: [.folder]) { result in
            if case .success(let folder) = result { folders.add(folder) }
        }
    }
}
