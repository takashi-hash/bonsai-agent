import ToolKit

/// See SearchFileNamesTool for why name and content search are separate tools.
public struct SearchFileContentsTool: AgentTool {
    let workspace: FileWorkspace

    public init(workspace: FileWorkspace) {
        self.workspace = workspace
    }

    public let name = "search_file_contents"
    public let displayName = "中身で探す"
    public let symbol = "magnifyingglass"
    public let description = "作業フォルダの中からファイルを中身の言葉で探す"
    public let parameters: [ToolParameter] = [
        .required("query", .string, "中身に含まれる言葉")
    ]

    static let sizeLimit = 2_000_000

    public func call(_ arguments: ToolArguments) async throws -> String {
        let query = try arguments.string("query")
        guard !query.isEmpty else { return "探す言葉が空です" }
        let folders = await workspace.access.workingFolders()
        let names = await workspace.names()
        var hits: [String] = []
        for url in WorkspaceWalker.items(in: folders) where hits.count < FileSearchReport.resultLimit {
            // A link is never looked through (FileAccess): it can lead anywhere, outside the home folder too.
            guard !url.isSymbolicLink, !url.isDirectory, DocumentKind(url).hasFastText, url.fileSize <= Self.sizeLimit,
                let text = try? await DocumentReader.read(url),
                let snippet = FileSearchReport.snippet(of: query, in: text)
            else { continue }
            hits.append("\(names.shown(url)): …\(snippet)…")
        }
        return FileSearchReport.text(hits, query: query, searchedBy: "中身")
    }
}
