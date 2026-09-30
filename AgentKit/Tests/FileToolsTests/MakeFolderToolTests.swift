import FileTools
import Testing
import ToolKit

struct MakeFolderToolTests {
    @Test func isHarmlessWhenTheFolderExists() async throws {
        let test = try TestWorkspace()
        defer { test.remove() }
        let tool = MakeFolderTool(workspace: test.workspace)
        #expect(try await tool.call(args(["path": .string("a/b")])).contains("作成しました"))
        #expect(try await tool.call(args(["path": .string("a/b")])).contains("既にあります"))
    }

    @Test func refusesWhenAFileHasTheName() async throws {
        let test = try TestWorkspace()
        defer { test.remove() }
        try test.write("a", "x")
        let error = await fileError { try await MakeFolderTool(workspace: test.workspace).call(args(["path": .string("a")])) }
        guard case .alreadyExists? = error else { Issue.record("expected alreadyExists, got \(String(describing: error))"); return }
    }
}
