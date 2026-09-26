import FileTools
import Foundation
import Testing
import ToolKit

/// Every change a tool makes can be taken back: after undo, the folders are exactly as before.
struct ToolUndoTests {
    static let changes = [
        SampleCall("create_file", { CreateFileTool(workspace: $0) }, ["path": .string("new/memo.txt"), "text": .string("x")]),
        SampleCall(
            "edit_file", { EditFileTool(workspace: $0) },
            ["path": .string("memo.txt"), "replace": .string("元の"), "with": .string("新しい")]),
        SampleCall("move", { MoveTool(workspace: $0) }, ["from": .string("memo.txt"), "to": .string("archive/memo.txt")]),
        SampleCall("make_folder", { MakeFolderTool(workspace: $0) }, ["path": .string("a/b")]),
        SampleCall("move_to_trash", { MoveToTrashTool(workspace: $0) }, ["path": .string("memo.txt")]),
    ]

    @Test(arguments: changes)
    func undoPutsEverythingBack(_ call: SampleCall) async throws {
        let test = try TestWorkspace()
        defer { test.remove() }
        try test.write("memo.txt", "元の内容")
        let before = snapshot(of: test.home)
        let id = UUID()
        _ = try await ToolCallContext.$callID.withValue(id) { try await call.run(on: test.workspace) }
        #expect(snapshot(of: test.home) != before)

        let changes = test.workspace.changes
        #expect(await changes.canUndo(callID: id))
        try await changes.undo(callID: id)
        #expect(snapshot(of: test.home) == before)
        #expect(await !changes.canUndo(callID: id))
    }
}
