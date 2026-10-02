import Foundation
import ToolKit

public struct ListFolderTool: AgentTool {
    let workspace: FileWorkspace

    public init(workspace: FileWorkspace) {
        self.workspace = workspace
    }

    public let name = "list_folder"
    public let displayName = "フォルダの中身を見る"
    public let symbol = "folder"
    public let description = "フォルダの中のファイルとフォルダを一覧する"
    public let parameters: [ToolParameter] = [
        .optional("path", .string, "フォルダのパス。省略すると作業フォルダ")
    ]

    static let limit = 100

    public func call(_ arguments: ToolArguments) async throws -> String {
        let folder = try await workspace.readable(try arguments.string("path", default: "."))
        let shown = await workspace.shown(folder)
        guard folder.exists else { throw FileToolError.notFound(shown) }
        guard folder.isDirectory else { throw FileToolError.notAFolder(shown) }

        let items = try FileManager.default
            .contentsOfDirectory(
                at: folder, includingPropertiesForKeys: [.isDirectoryKey, .fileSizeKey], options: [.skipsHiddenFiles]
            )
            .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
        guard !items.isEmpty else { return "\(shown) は空のフォルダです" }

        var lines = items.prefix(Self.limit).map(Self.line(for:))
        if items.count > Self.limit { lines.append("…ほか \(items.count - Self.limit) 件") }
        return "\(shown) の中身（\(items.count)件）:\n" + lines.joined(separator: "\n")
    }

    /// "name/" for a folder, "name（1 KB）" for a file.
    static func line(for item: URL) -> String {
        if item.isDirectory { return item.lastPathComponent + "/" }
        return "\(item.lastPathComponent)（\(ByteCountFormatter.string(fromByteCount: Int64(item.fileSize), countStyle: .file))）"
    }
}
