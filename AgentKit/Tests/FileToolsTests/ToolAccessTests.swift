import FileTools
import Foundation
import Testing
import ToolKit

/// Every tool goes through FileAccess: the looking tools read outside the working folders without
/// asking; the changing tools ask first there, and change nothing when the person refuses.
struct ToolAccessTests {
    /// ~/other is in the home folder but not a working folder.
    static let looksOutside = [
        SampleCall("list_folder", { ListFolderTool(workspace: $0) }, ["path": .string("~/other")]),
        SampleCall("read_file", { ReadFileTool(workspace: $0) }, ["path": .string("~/other/memo.txt")]),
    ]

    static let changesOutside = [
        SampleCall("create_file", { CreateFileTool(workspace: $0) }, ["path": .string("~/other/new.txt"), "text": .string("x")]),
        SampleCall("edit_file", { EditFileTool(workspace: $0) }, ["path": .string("~/other/memo.txt"), "with": .string("追記")]),
        SampleCall("move", { MoveTool(workspace: $0) }, ["from": .string("~/other/memo.txt"), "to": .string("memo.txt")]),
        SampleCall("make_folder", { MakeFolderTool(workspace: $0) }, ["path": .string("~/other/new")]),
        SampleCall("move_to_trash", { MoveToTrashTool(workspace: $0) }, ["path": .string("~/other/memo.txt")]),
    ]

    @Test(arguments: looksOutside)
    func lookingToolsDoNotAsk(_ call: SampleCall) async throws {
        let test = try TestWorkspace(approves: false)
        defer { test.remove() }
        try test.write("~/other/memo.txt", "元の内容")
        #expect(try await call.run(on: test.workspace).contains("memo.txt"))
        #expect(await test.approver.requests.isEmpty)
    }

    @Test(arguments: changesOutside)
    func changingToolsAskFirstAndChangeNothingWhenRefused(_ call: SampleCall) async throws {
        let test = try TestWorkspace(approves: false)
        defer { test.remove() }
        try test.write("~/other/memo.txt", "元の内容")
        let before = snapshot(of: test.home)
        #expect(await fileError { try await call.run(on: test.workspace) } == .folderNotAllowed("~/other"))
        #expect(await test.approver.requests.map(\.target) == ["~/other"])
        #expect(snapshot(of: test.home) == before)
    }
}
