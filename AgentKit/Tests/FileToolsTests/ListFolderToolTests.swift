import FileTools
import Foundation
import Testing
import ToolKit

struct ListFolderToolTests {
    @Test func listsFoldersAndFilesInNameOrder() async throws {
        let test = try TestWorkspace()
        defer { test.remove() }
        try test.write("b.txt", "b")
        try test.write("a/inner.txt", "x")
        let reply = try await ListFolderTool(workspace: test.workspace).call(args([:]))
        #expect(reply.contains("a/"))
        #expect(reply.contains("b.txt"))
        #expect(reply.range(of: "a/")!.lowerBound < reply.range(of: "b.txt")!.lowerBound)
    }

    @Test func saysWhenAFolderIsEmpty() async throws {
        let test = try TestWorkspace()
        defer { test.remove() }
        try FileManager.default.createDirectory(at: test.root.appending(path: "empty"), withIntermediateDirectories: true)
        #expect(try await ListFolderTool(workspace: test.workspace).call(args(["path": .string("empty")])).contains("空"))
    }

    @Test func refusesFilesAndMissingFolders() async throws {
        let test = try TestWorkspace()
        defer { test.remove() }
        try test.write("a.txt", "x")
        let tool = ListFolderTool(workspace: test.workspace)
        #expect(await fileError { try await tool.call(args(["path": .string("a.txt")])) } == .notAFolder("a.txt"))
        #expect(await fileError { try await tool.call(args(["path": .string("none")])) } == .notFound("none"))
    }
}
