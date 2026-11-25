import FileTools
import Foundation
import Testing
import ToolKit

/// Where the tools may look and change things, and when the person is asked. The tools themselves
/// are checked against these rules in ToolAccessTests.
struct FileAccessTests {
    @Test func looksInTheHomeFolderAndTheWorkingFoldersOnly() async throws {
        let test = try TestWorkspace()
        defer { test.remove() }
        let access = test.workspace.access
        let secret = test.outside.appending(path: "secret.txt")
        try await access.checkReadable(test.url("notes/a.txt"))
        try await access.checkReadable(test.url("~/other/b.txt"))
        #expect(await fileError { try await access.checkReadable(secret) } == .outsideReach(secret.path))
        await test.folders.add(test.outside)
        try await access.checkReadable(secret)
        #expect(await test.approver.requests.isEmpty)
    }

    /// The person can change the working folders at any time; relative paths follow at once.
    @Test func relativePathsStartInTheFirstWorkingFolderNow() async throws {
        let test = try TestWorkspace()
        defer { test.remove() }
        #expect(await test.workspace.access.names().url("memo.txt") == test.url("memo.txt"))
        await test.folders.set([test.other, test.root])
        #expect(await test.workspace.access.names().url("memo.txt") == test.url("~/other/memo.txt"))
    }

    /// A link can lead anywhere; a dangling one would even let a new file appear outside.
    @Test func neverGoesThroughALink() async throws {
        let test = try TestWorkspace()
        defer { test.remove() }
        try FileManager.default.createSymbolicLink(at: test.url("link"), withDestinationURL: test.outside)
        try FileManager.default.createSymbolicLink(
            at: test.url("note.txt"), withDestinationURL: test.outside.appending(path: "planted.txt"))
        let access = test.workspace.access
        #expect(await fileError { try await access.checkReadable(test.url("link/secret.txt")) } == .symbolicLink("link"))
        #expect(await fileError { try await access.checkChangeable(test.url("note.txt"), action: "作る", kind: .adds) } == .symbolicLink("note.txt"))
    }

    @Test func changesInsideTheWorkingFoldersWithoutAsking() async throws {
        let test = try TestWorkspace()
        defer { test.remove() }
        try await test.workspace.access.checkChangeable(test.url("notes/new.txt"), action: "作る", kind: .adds)
        #expect(await test.approver.requests.isEmpty)
    }

    /// The person is asked about the nearest folder that exists, and then it is a working folder.
    @Test func asksOncePerFolderOutsideTheWorkingFolders() async throws {
        let test = try TestWorkspace()
        defer { test.remove() }
        let access = test.workspace.access
        try await access.checkChangeable(test.url("~/other/new/a.txt"), action: "作る", kind: .adds)
        try await access.checkChangeable(test.url("~/other/b.txt"), action: "作る", kind: .adds)
        #expect(await test.approver.requests.map(\.target) == ["~/other"])
        #expect(await test.folders.current().map(\.lastPathComponent) == ["work", "other"])
    }

    /// The refusal is also noted in the answer's record (a child agent's report says so).
    @Test func aRefusedFolderIsNotAskedAboutAgain() async throws {
        let test = try TestWorkspace(approves: false)
        defer { test.remove() }
        let access = test.workspace.access
        let turn = TurnRecord()
        await ToolCallContext.$turn.withValue(turn) {
            for name in ["a.txt", "b.txt"] {
                #expect(await fileError { try await access.checkChangeable(test.url("~/other/\(name)"), action: "作る", kind: .adds) } == .folderNotAllowed("~/other"))
            }
        }
        #expect(await test.approver.requests.count == 1)
        #expect(turn.refusals == 1)
    }

    /// A web page read earlier in the same answer may have asked for the change, so changing what
    /// exists is asked about (adding something new is not); a refusal holds for the answer.
    @Test func asksBeforeChangingWhatExistsAfterAWebPage() async throws {
        let test = try TestWorkspace(approves: false)
        defer { test.remove() }
        try test.write("todo.txt", "卵")
        let turn = TurnRecord()
        turn.noteUntrustedText()
        let access = test.workspace.access
        try await ToolCallContext.$turn.withValue(turn) {
            try await access.checkChangeable(test.url("new.txt"), action: "作る", kind: .adds)
            for _ in 0..<2 {
                #expect(await fileError { try await access.checkChangeable(test.url("todo.txt"), action: "ゴミ箱に移す", kind: .removes) } == .changeRefused("todo.txt", after: .webPage))
            }
        }
        #expect(await test.approver.requests.map(\.action) == ["ウェブページを読んだ後の変更"])
        #expect(turn.refusals == 1)
    }

    /// In peer mode (the conversation holds the other Mac's text) the reach is the working folders:
    /// a change elsewhere in the home folder is refused without asking to add the folder, which
    /// would outlast the conversation. In them every change is asked about, adding something new
    /// too, and a refusal holds for the answer. The other Mac's text was there from the answer's
    /// start, so the card names it even after a web page came in.
    @Test func staysInTheWorkingFoldersAndAsksBeforeEveryChangeInPeerMode() async throws {
        let test = try TestWorkspace(approves: false)
        defer { test.remove() }
        let access = test.workspace.access
        await inPeerMode {
            ToolCallContext.turn?.noteUntrustedText()
            #expect(await fileError { try await access.checkChangeable(test.url("~/other/a.txt"), action: "作る", kind: .adds) } == .outsideWorkingFolders("~/other/a.txt"))
            for _ in 0..<2 {
                #expect(await fileError { try await access.checkChangeable(test.url("new.txt"), action: "作る", kind: .adds) } == .changeRefused("new.txt", after: .otherMac))
            }
        }
        #expect(await test.approver.requests.map(\.action) == ["ほかの Mac から来た文の後の変更"])
    }

    /// The own folder (a request's `received/<short id>/`) only spares cards, it never widens the
    /// reach: one outside the working folders (the main folder changed meanwhile) is refused there.
    @Test func theOwnFolderNeverWidensTheReach() async throws {
        let test = try TestWorkspace(approves: false)
        defer { test.remove() }
        let inbox = test.url("~/other/received/7c1e2a90")
        let error = await inPeerMode(ownFolder: inbox) {
            await fileError { try await test.workspace.access.checkChangeable(inbox.appending(path: "a.txt"), action: "作る", kind: .adds) }
        }
        #expect(error == .outsideWorkingFolders("~/other/received/7c1e2a90/a.txt"))
        #expect(await test.approver.requests.isEmpty)
    }

    /// Refused without asking: adding the home folder would allow changing everything in it.
    @Test func neverChangesOutsideHomeDirectlyInHomeOrAFolderItself() async throws {
        let test = try TestWorkspace()
        defer { test.remove() }
        let access = test.workspace.access
        let outside = test.outside.appending(path: "a.txt")
        #expect(await fileError { try await access.checkChangeable(outside, action: "作る", kind: .adds) } == .outsideReach(outside.path))
        #expect(await fileError { try await access.checkChangeable(test.url("~/memo.txt"), action: "作る", kind: .adds) } == .homeFolderTop("~/memo.txt"))
        #expect(await fileError { try await access.checkChangeable(test.url("~/new/a.txt"), action: "作る", kind: .adds) } == .homeFolderTop("~/new/a.txt"))
        #expect(await fileError { try await access.checkChangeable(test.root, action: "移す", kind: .adds) } == .cannotChangeWorkingFolder("."))
        #expect(await fileError { try await access.checkChangeable(test.home, action: "移す", kind: .adds) } == .cannotChangeWorkingFolder("~"))
        #expect(await test.approver.requests.isEmpty)
    }
}
