import FileTools
import Foundation
import Testing
import ToolKit

/// The rules of taking back that are not about one tool (each tool's undo is in ToolUndoTests).
struct FileChangesTests {
    @Test func undoTakesBackOnlyThatCall() async throws {
        let test = try TestWorkspace()
        defer { test.remove() }
        let create = CreateFileTool(workspace: test.workspace)
        let first = UUID()
        let second = UUID()
        _ = try await ToolCallContext.$callID.withValue(first) { try await create.call(args(["path": .string("a.txt"), "text": .string("a")])) }
        _ = try await ToolCallContext.$callID.withValue(second) { try await create.call(args(["path": .string("b.txt"), "text": .string("b")])) }
        try await test.workspace.changes.undo(callID: first)
        #expect(!test.exists("a.txt") && test.exists("b.txt"))
        #expect(await test.workspace.changes.canUndo(callID: second))
    }

    @Test func undoNeverOverwritesWhatIsInTheWay() async throws {
        let test = try TestWorkspace()
        defer { test.remove() }
        try test.write("draft.md", "下書き")
        let id = UUID()
        _ = try await ToolCallContext.$callID.withValue(id) {
            try await MoveTool(workspace: test.workspace).call(args(["from": .string("draft.md"), "to": .string("final.md")]))
        }
        try test.write("draft.md", "新しい下書き")
        let error = await fileError { try await test.workspace.changes.undo(callID: id) }
        guard case .alreadyExists? = error else { Issue.record("expected alreadyExists, got \(String(describing: error))"); return }
        #expect(try test.read("draft.md") == "新しい下書き")
        #expect(try test.read("final.md") == "下書き")
        #expect(await test.workspace.changes.canUndo(callID: id))
    }
}
