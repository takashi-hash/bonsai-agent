import Foundation
import ToolKit

/// Changes part of a text file, so the model writes only what changes (writing runs at about
/// 20 tokens/s, five times slower than reading). The file is copied first, so the change can be
/// taken back (see FileChanges).
///
/// Arguments read "replace X with Y", and path/replace/with is also their alphabetical order, so the
/// model writes them in the order the history is re-rendered in (see AgentTool.parameters).
public struct EditFileTool: AgentTool {
    let workspace: FileWorkspace

    public init(workspace: FileWorkspace) {
        self.workspace = workspace
    }

    public let name = "edit_file"
    public let displayName = "ファイルを書き換える"
    public let symbol = "pencil"
    public let description = "テキストファイルの一部を書き換える。replace を省くと末尾に追記する"
    public let parameters: [ToolParameter] = [
        .required("path", .string, "ファイルのパス"),
        .optional("replace", .string, "置き換える元の文字列。ファイル内で1か所だけのもの"),
        .required("with", .string, "新しい文字列"),
    ]

    public func call(_ arguments: ToolArguments) async throws -> String {
        let url = try await workspace.readable(try arguments.string("path"))
        let newText = try arguments.string("with")
        let oldText = try arguments.string("replace", default: "")
        let shown = await workspace.shown(url)
        guard url.exists else { throw FileToolError.notFound(shown) }
        guard !url.isDirectory else { throw FileToolError.notAFile(shown) }
        guard DocumentKind(url).isEditable else {
            throw FileToolError.unsupportedFormat(shown, hint: "書き換えられるのはテキスト形式のファイルだけです")
        }
        var file = try TextFile.read(url)
        if oldText.isEmpty {
            let needsBreak = !file.text.isEmpty && !file.text.hasSuffix("\n") && !newText.hasPrefix("\n")
            file.text += (needsBreak ? "\n" : "") + newText
        } else {
            let count = file.text.components(separatedBy: oldText).count - 1
            guard count > 0 else { throw FileToolError.textNotFound(shown) }
            guard count == 1 else { throw FileToolError.textNotUnique(shown, count: count) }
            file.text = file.text.replacingOccurrences(of: oldText, with: newText)
        }
        let edited = file
        try await workspace.editFile(url) { try edited.write(to: $0) }
        return oldText.isEmpty ? "追記しました: \(shown)" : "書き換えました: \(shown)"
    }
}
