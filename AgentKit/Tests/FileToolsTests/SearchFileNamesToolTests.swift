import FileTools
import Testing
import ToolKit

struct SearchFileNamesToolTests {
    @Test func findsFilesAndFoldersByName() async throws {
        let test = try TestWorkspace()
        defer { test.remove() }
        try test.write("reports/2024_見積書.txt", "見積金額: 120,000円")
        let tool = SearchFileNamesTool(workspace: test.workspace)
        #expect(try await tool.call(args(["query": .string("見積")])).contains("reports/2024_見積書.txt"))
        #expect(try await tool.call(args(["query": .string("reports")])).contains("reports/"))
    }

    @Test func doesNotLookInsideFiles() async throws {
        let test = try TestWorkspace()
        defer { test.remove() }
        try test.write("notes/meeting.txt", "議題は駐車場の利用ルール")
        let reply = try await SearchFileNamesTool(workspace: test.workspace).call(args(["query": .string("駐車場")]))
        #expect(reply.contains("一致するファイルはありません"))
    }
}
