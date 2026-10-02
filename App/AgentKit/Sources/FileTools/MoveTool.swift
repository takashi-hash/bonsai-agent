import Foundation
import ToolKit

/// Moves or renames a file or folder. Never overwrites: an existing destination is an error.
public struct MoveTool: AgentTool {
    let workspace: FileWorkspace

    public init(workspace: FileWorkspace) {
        self.workspace = workspace
    }

    public let name = "move"
    public let displayName = "移動・名前の変更"
    public let symbol = "arrow.right"
    public let description = "ファイルやフォルダを移動する・名前を変える"
    public let parameters: [ToolParameter] = [
        .required("from", .string, "元のパス"),
        .required("to", .string, "新しいパス。既存のフォルダを指定するとその中へ移す"),
    ]
    public let shownParameters = ["from", "to"]

    public func call(_ arguments: ToolArguments) async throws -> String {
        let source = try await workspace.readable(try arguments.string("from"))
        var destination = try await workspace.readable(try arguments.string("to"))
        let names = await workspace.names()
        guard source.exists else { throw FileToolError.notFound(names.shown(source)) }
        // Like Finder: moving onto an existing folder puts the item inside it.
        if destination.exists, destination.isDirectory {
            destination = destination.appending(path: source.lastPathComponent)
        }
        let from = names.shown(source)
        let to = names.shown(destination)
        guard !destination.exists else {
            throw FileToolError.alreadyExists(to, hint: "上書きはしません。別の名前にしてください")
        }
        try await workspace.move(source, to: destination)
        return "移動しました: \(from) → \(to)"
    }
}
