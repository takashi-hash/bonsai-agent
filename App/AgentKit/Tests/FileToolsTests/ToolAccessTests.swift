import FileTools
import Testing
import ToolKit

/// Every tool goes through FileAccess: the looking tools read outside the working folders without
/// asking; the changing tools ask first there, and change nothing when the person refuses. In peer
/// mode (the conversation holds the other Mac's text, or its reply came into the answer) the looking
/// tools stay in the working folders, and the changing tools ask there too (FileAccessTests checks
/// what a refusal does then), except in a request's own folder.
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

    /// In the working folder, where nothing is asked outside peer mode.
    static let changesInside = [
        SampleCall("create_file", { CreateFileTool(workspace: $0) }, ["path": .string("new.txt"), "text": .string("x")]),
        SampleCall("edit_file", { EditFileTool(workspace: $0) }, ["path": .string("memo.txt"), "with": .string("追記")]),
        SampleCall("move", { MoveTool(workspace: $0) }, ["from": .string("memo.txt"), "to": .string("moved.txt")]),
        SampleCall("make_folder", { MakeFolderTool(workspace: $0) }, ["path": .string("new")]),
        SampleCall("move_to_trash", { MoveToTrashTool(workspace: $0) }, ["path": .string("memo.txt")]),
    ]

    /// In a request's own folder (`received/<short id>/`), and whether the call asks in peer mode.
    static let changesInTheOwnFolder: [(SampleCall, Bool)] = [
        (SampleCall("create_file", { CreateFileTool(workspace: $0) }, ["path": .string("received/7c1e2a90/new.txt"), "text": .string("x")]), false),
        (SampleCall("edit_file", { EditFileTool(workspace: $0) }, ["path": .string("received/7c1e2a90/memo.txt"), "with": .string("追記")]), false),
        (SampleCall("make_folder", { MakeFolderTool(workspace: $0) }, ["path": .string("received/7c1e2a90/new")]), false),
        (SampleCall("move", { MoveTool(workspace: $0) }, ["from": .string("received/7c1e2a90/memo.txt"), "to": .string("received/7c1e2a90/moved.txt")]), true),
        (SampleCall("move", { MoveTool(workspace: $0) }, ["from": .string("memo.txt"), "to": .string("received/7c1e2a90/in.txt")]), true),
        (SampleCall("move_to_trash", { MoveToTrashTool(workspace: $0) }, ["path": .string("received/7c1e2a90/memo.txt")]), true),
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

    @Test(arguments: looksOutside, PeerEntry.allCases)
    func lookingToolsStayInTheWorkingFoldersInPeerMode(_ call: SampleCall, _ entry: PeerEntry) async throws {
        let test = try TestWorkspace(approves: false)
        defer { test.remove() }
        try test.write("~/other/memo.txt", "元の内容")
        let error = await inPeerMode(entry) { await fileError { try await call.run(on: test.workspace) } }
        #expect(error == .outsideWorkingFolders(call.arguments["path"]?.text ?? ""))
        #expect(await test.approver.requests.isEmpty)
    }

    /// One card per change, a move included (its destination is not a second change).
    @Test(arguments: changesInside, PeerEntry.allCases)
    func changingToolsAskOnceInTheWorkingFoldersInPeerMode(_ call: SampleCall, _ entry: PeerEntry) async throws {
        let test = try TestWorkspace(approves: true)
        defer { test.remove() }
        try test.write("memo.txt", "元の内容")
        _ = try await inPeerMode(entry) { try await call.run(on: test.workspace) }
        #expect(await test.approver.requests.map(\.action) == ["ほかの Mac から来た文の後の変更"])
    }

    /// Adding and rewriting files in the request's own folder is its own business; taking
    /// something away is asked about as anywhere, moving something in too (it leaves where it was).
    @Test(arguments: changesInTheOwnFolder)
    func inTheOwnFolderOnlyTakingSomethingAwayAsksInPeerMode(_ call: SampleCall, _ asks: Bool) async throws {
        let test = try TestWorkspace(approves: true)
        defer { test.remove() }
        try test.write("memo.txt", "元の内容")
        try test.write("received/7c1e2a90/memo.txt", "元の内容")
        _ = try await inPeerMode(ownFolder: test.url("received/7c1e2a90")) { try await call.run(on: test.workspace) }
        #expect(await test.approver.requests.map(\.action) == (asks ? ["ほかの Mac から来た文の後の変更"] : []))
    }
}
