import AppKit
import SwiftUI

/// One working folder: its name over its place, "メイン" on the one relative paths start in (and
/// where things go when no place was said), and × to remove it when the pointer is over the row.
/// The context menu makes it the main one or opens it in Finder.
struct FolderRow: View {
    let folder: URL
    let isMain: Bool
    let canRemove: Bool
    let onMakeMain: () -> Void
    let onRemove: () -> Void
    @State private var isHovering = false

    static let mainHelp = "メインの作業フォルダ。相対パスの起点で、場所を言わずに頼んだものはここに作られる。検索はどの作業フォルダも対象"

    var body: some View {
        Label {
            HStack(spacing: 6) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(folder.lastPathComponent).lineLimit(1)
                    Text(parent).font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                }
                Spacer(minLength: 0)
                if isMain {
                    SidebarBadge(text: "メイン", help: Self.mainHelp)
                }
                if canRemove, isHovering {
                    Button("作業フォルダから外す", systemImage: "xmark.circle.fill", action: onRemove)
                        .labelStyle(.iconOnly)
                        .buttonStyle(.borderless)
                        .foregroundStyle(.secondary)
                }
            }
        } icon: {
            Image(systemName: isMain ? "folder.fill" : "folder")
                .foregroundStyle(isMain ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
        }
        .contentShape(Rectangle())
        .onHover { isHovering = $0 }
        .contextMenu {
            if !isMain { Button("メインにする", action: onMakeMain) }
            Button("Finder で開く") { NSWorkspace.shared.open(folder) }
            if canRemove { Button("作業フォルダから外す", action: onRemove) }
        }
        .help(isMain ? Self.mainHelp : "作業フォルダ。右クリックでメインにできる")
    }

    private var parent: String {
        (folder.deletingLastPathComponent().path as NSString).abbreviatingWithTildeInPath
    }
}
