import FileTools
import Foundation
import Testing
import ToolKit

struct MoveToolTests {
    @Test func renames() async throws {
        let test = try TestWorkspace()
        defer { test.remove() }
        try test.write("draft.md", "下書き")
        _ = try await MoveTool(workspace: test.workspace).call(args(["from": .string("draft.md"), "to": .string("final.md")]))
        #expect(test.exists("final.md") && !test.exists("draft.md"))
    }

    @Test func movesIntoAnExistingFolder() async throws {
        let test = try TestWorkspace()
        defer { test.remove() }
        try test.write("old.txt", "古い")
        try FileManager.default.createDirectory(at: test.url("archive"), withIntermediateDirectories: true)
        _ = try await MoveTool(workspace: test.workspace).call(args(["from": .string("old.txt"), "to": .string("archive")]))
        #expect(test.exists("archive/old.txt") && !test.exists("old.txt"))
    }

    @Test func neverOverwrites() async throws {
        let test = try TestWorkspace()
        defer { test.remove() }
        try test.write("a.md", "a")
        try test.write("b.md", "b")
        let clash = await fileError {
            try await MoveTool(workspace: test.workspace).call(args(["from": .string("a.md"), "to": .string("b.md")]))
        }
        guard case .alreadyExists? = clash else { Issue.record("expected alreadyExists, got \(String(describing: clash))"); return }
        #expect(try test.read("b.md") == "b")
    }
}
