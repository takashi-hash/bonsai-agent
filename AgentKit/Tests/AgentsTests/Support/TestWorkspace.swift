import FileTools
import Foundation
import ToolKit

/// A throwaway home folder with one working folder (`home/work`) for one test, and a workspace on
/// it whose stand-in person approves everything.
struct TestWorkspace {
    let base: URL
    let workspace: FileWorkspace
    var home: URL { base.appending(path: "home") }
    var work: URL { home.appending(path: "work") }

    init() throws {
        base = FileManager.default.temporaryDirectory
            .appending(path: "agents-test-\(UUID().uuidString)").resolvingSymlinksInPath()
        let work = base.appending(path: "home/work")
        try FileManager.default.createDirectory(at: work, withIntermediateDirectories: true)
        workspace = FileWorkspace(
            home: base.appending(path: "home"), folders: InMemoryWorkingFolders([work]), approver: RecordingApprover(approves: true),
            changes: FileChanges(backups: base.appending(path: "history"), trash: .folder(base.appending(path: "trash"))))
    }

    /// Writes a file at a path relative to the working folder, making its folders.
    func write(_ path: String, _ text: String) throws {
        let url = work.appending(path: path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)
    }

    func read(_ path: String) throws -> String {
        try String(contentsOf: work.appending(path: path), encoding: .utf8)
    }

    func remove() {
        try? FileManager.default.removeItem(at: base)
    }
}
