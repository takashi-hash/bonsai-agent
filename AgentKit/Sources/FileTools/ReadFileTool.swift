import Foundation
import ToolKit

/// Returns a slice of the text, not the whole file: the model reads about 110 tokens/s
/// (1,000 Japanese characters take about 7 s), so long files are read in parts.
public struct ReadFileTool: AgentTool {
    let workspace: FileWorkspace

    public init(workspace: FileWorkspace) {
        self.workspace = workspace
    }

    public let name = "read_file"
    public let displayName = "ファイルを読む"
    public let symbol = "doc.text"
    public let description = "ファイルの中身を読む（テキスト・Word・PDF・画像の文字）"
    public let parameters: [ToolParameter] = [
        .required("path", .string, "ファイルのパス"),
        .optional("start", .integer, "何文字目から読むか（0から数える）。省略すると先頭から"),
        .optional("stop", .integer, "何文字目の手前まで読むか。省略すると start から1000文字"),
    ]

    static let defaultLength = 1_000
    static let maximumLength = 4_000

    public func call(_ arguments: ToolArguments) async throws -> String {
        let url = try await workspace.readable(try arguments.string("path"))
        let shown = await workspace.shown(url)
        guard url.exists else { throw FileToolError.notFound(shown) }
        guard !url.isDirectory else { throw FileToolError.notAFile(shown) }

        let start = max(0, try arguments.integer("start", default: 0))
        let stop = try arguments.integer("stop", default: start + Self.defaultLength)
        let length = min(max(1, stop - start), Self.maximumLength)
        let text = try await DocumentReader.read(url)
        guard start < text.count || text.isEmpty else {
            throw FileToolError.invalidRange(shown, total: text.count)
        }
        let part = text.dropFirst(start).prefix(length)
        let end = start + part.count
        var reply = "［\(shown)］全\(text.count)文字のうち \(start + 1)〜\(end)文字目\n\(part)"
        if end < text.count { reply += "\n（続きは start=\(end) で読めます）" }
        return reply
    }
}
