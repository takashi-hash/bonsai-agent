import Foundation
import ToolKit

public struct MakeFolderTool: AgentTool {
    let workspace: FileWorkspace

    public init(workspace: FileWorkspace) {
        self.workspace = workspace
    }

    public let name = "make_folder"
    public let displayName = "フォルダを作る"
    public let symbol = "folder.badge.plus"
    public let description = "フォルダを作る"
    public let parameters: [ToolParameter] = [
        .required("path", .string, "作るフォルダのパス")
    ]

    public func call(_ arguments: ToolArguments) async throws -> String {
        let url = try await workspace.readable(try arguments.string("path"))
        let shown = await workspace.shown(url)
        if url.exists {
            guard url.isDirectory else {
                throw FileToolError.alreadyExists(shown, hint: "同じ名前のファイルがあります")
            }
            return "既にあります: \(shown)/"
        }
        try await workspace.makeFolder(url)
        return "作成しました: \(shown)/"
    }
}
