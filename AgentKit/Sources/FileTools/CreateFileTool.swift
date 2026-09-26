import Foundation
import ToolKit

/// Creates a new file. Never overwrites: an existing file is an error that points to edit_file.
public struct CreateFileTool: AgentTool {
    let workspace: FileWorkspace

    public init(workspace: FileWorkspace) {
        self.workspace = workspace
    }

    public let name = "create_file"
    public let displayName = "ファイルを作る"
    public let symbol = "doc.badge.plus"
    public let description = "新しいファイルを作る（テキスト・Markdown・CSV・Word など）"
    public let parameters: [ToolParameter] = [
        .required("path", .string, "作るファイルのパス。拡張子で形式が決まる"),
        .required("text", .string, "ファイルの中身"),
    ]

    public func call(_ arguments: ToolArguments) async throws -> String {
        let url = try await workspace.readable(try arguments.string("path"))
        let text = try arguments.string("text")
        let shown = await workspace.shown(url)
        guard !url.exists else {
            throw FileToolError.alreadyExists(shown, hint: "書き換えるときは edit_file を使ってください")
        }
        try await workspace.createFile(url) { try await DocumentWriter.write(text, to: $0) }
        return "作成しました: \(shown)（\(text.count)文字）"
    }
}
