import Foundation
import ToolKit

/// Deletes by moving to the trash, so it can be taken back.
public struct MoveToTrashTool: AgentTool {
    let workspace: FileWorkspace

    public init(workspace: FileWorkspace) {
        self.workspace = workspace
    }

    public let name = "move_to_trash"
    public let displayName = "ゴミ箱へ移す"
    public let symbol = "trash"
    public let description = "ファイルやフォルダをゴミ箱に移す（削除）"
    public let parameters: [ToolParameter] = [
        .required("path", .string, "消すファイルかフォルダのパス")
    ]

    public func call(_ arguments: ToolArguments) async throws -> String {
        let url = try await workspace.readable(try arguments.string("path"))
        let shown = await workspace.shown(url)
        guard url.exists else { throw FileToolError.notFound(shown) }
        try await workspace.moveToTrash(url)
        return "ゴミ箱に移しました: \(shown)"
    }
}
