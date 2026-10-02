import FileTools
import Testing
import ToolKit

struct EditFileToolTests {
    @Test func withoutReplaceItAppendsALine() async throws {
        let test = try TestWorkspace()
        defer { test.remove() }
        try test.write("todo.txt", "卵を買う")
        _ = try await EditFileTool(workspace: test.workspace).call(args(["path": .string("todo.txt"), "with": .string("牛乳を買う")]))
        #expect(try test.read("todo.txt") == "卵を買う\n牛乳を買う")
    }

    @Test func replaceNeedsAUniqueMatch() async throws {
        let test = try TestWorkspace()
        defer { test.remove() }
        try test.write("todo.txt", "卵を買う\n郵便を出す\n郵便を出す\n")
        let tool = EditFileTool(workspace: test.workspace)
        _ = try await tool.call(args(["path": .string("todo.txt"), "replace": .string("卵"), "with": .string("パン")]))
        #expect(try test.read("todo.txt").hasPrefix("パンを買う"))
        #expect(await fileError { try await tool.call(args(["path": .string("todo.txt"), "replace": .string("郵便"), "with": .string("x")])) } == .textNotUnique("todo.txt", count: 2))
        #expect(await fileError { try await tool.call(args(["path": .string("todo.txt"), "replace": .string("存在しない"), "with": .string("x")])) } == .textNotFound("todo.txt"))
    }

    @Test func onlyEditsTextFormats() async throws {
        let test = try TestWorkspace()
        defer { test.remove() }
        try test.write("report.docx", "x")
        let error = await fileError {
            try await EditFileTool(workspace: test.workspace).call(args(["path": .string("report.docx"), "with": .string("y")]))
        }
        guard case .unsupportedFormat? = error else { Issue.record("expected unsupportedFormat, got \(String(describing: error))"); return }
    }
}
