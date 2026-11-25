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

    /// After a restart the copies of edited files cannot be put back any more: they are removed,
    /// and nothing else in the folder is.
    @Test func copiesFromEarlierRunsAreRemovedAndNothingElse() async throws {
        let test = try TestWorkspace()
        defer { test.remove() }
        try test.write("memo.md", "前の内容")
        _ = try await EditFileTool(workspace: test.workspace).call(
            args(["path": .string("memo.md"), "replace": .string("前の"), "with": .string("新しい")]))
        let history = test.base.appending(path: "history")
        try Data("自分で置いたもの".utf8).write(to: history.appending(path: "keep.txt"))
        #expect(try FileManager.default.contentsOfDirectory(atPath: history.path).count == 2)

        FileChanges.removeEarlierCopies(in: history)
        #expect(try FileManager.default.contentsOfDirectory(atPath: history.path) == ["keep.txt"])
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

    /// What a call left created or changed, for the card that sends files back to the other Mac:
    /// files it made (also in a new folder), edited or moved, where they are now; not a file it
    /// trashed, not the folder, not another call's file, and nothing once the call was taken back.
    @Test func listsTheFilesACallLeftCreatedOrChanged() async throws {
        let test = try TestWorkspace()
        defer { test.remove() }
        try test.write("c.txt", "前の内容")
        try test.write("d.txt", "動かす")
        let run = UUID()
        try await ToolCallContext.$callID.withValue(run) {
            _ = try await CreateFileTool(workspace: test.workspace).call(args(["path": .string("a.txt"), "text": .string("a")]))
            _ = try await CreateFileTool(workspace: test.workspace).call(args(["path": .string("new/b.txt"), "text": .string("b")]))
            _ = try await EditFileTool(workspace: test.workspace).call(
                args(["path": .string("c.txt"), "replace": .string("前の"), "with": .string("新しい")]))
            _ = try await MoveTool(workspace: test.workspace).call(args(["from": .string("d.txt"), "to": .string("e.txt")]))
            _ = try await CreateFileTool(workspace: test.workspace).call(args(["path": .string("f.txt"), "text": .string("f")]))
            _ = try await MoveToTrashTool(workspace: test.workspace).call(args(["path": .string("f.txt")]))
        }
        _ = try await ToolCallContext.$callID.withValue(UUID()) {
            try await CreateFileTool(workspace: test.workspace).call(args(["path": .string("g.txt"), "text": .string("g")]))
        }

        #expect(await test.workspace.changes.files(changedBy: run).map(\.path) == ["a.txt", "new/b.txt", "c.txt", "e.txt"].map { test.url($0).path })
        try await test.workspace.changes.undo(callID: run)
        #expect(await test.workspace.changes.files(changedBy: run).isEmpty)
    }
}
