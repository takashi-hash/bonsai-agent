import Foundation
import ToolKit

/// Searching by name and by content are two tools with one argument each, not one tool with a flag:
/// the model then cannot forget the flag, and a one-argument call is always re-rendered into the
/// history exactly as the model wrote it (see AgentTool.parameters).
public struct SearchFileNamesTool: AgentTool {
    let workspace: FileWorkspace

    public init(workspace: FileWorkspace) {
        self.workspace = workspace
    }

    public let name = "search_file_names"
    public let displayName = "名前で探す"
    public let symbol = "magnifyingglass"
    public let description = "作業フォルダの中からファイルやフォルダを名前で探す"
    public let parameters: [ToolParameter] = [
        .required("query", .string, "名前に含まれる言葉")
    ]

    public func call(_ arguments: ToolArguments) async throws -> String {
        let query = try arguments.string("query")
        guard !query.isEmpty else { return "探す言葉が空です" }
        let folders = await workspace.access.workingFolders()
        let names = await workspace.names()
        let hits = WorkspaceWalker.items(in: folders)
            .filter { $0.lastPathComponent.localizedCaseInsensitiveContains(query) }
            .prefix(FileSearchReport.resultLimit)
            .map { $0.isDirectory ? names.shown($0) + "/" : names.shown($0) }
        return FileSearchReport.text(Array(hits), query: query, searchedBy: "名前")
    }
}
