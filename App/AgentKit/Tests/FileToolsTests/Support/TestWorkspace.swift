import FileTools
import Foundation
import ToolKit

/// A throwaway setup for one test:
///   home/          stands in for the home folder
///   home/work/     the (main) working folder
///   home/other/    a folder in the home folder that is not a working folder
///   outside/       outside the home folder
///   trash/, history/
struct TestWorkspace {
    let base: URL
    let approver: RecordingApprover
    let folders: InMemoryWorkingFolders
    let workspace: FileWorkspace
    var home: URL { base.appending(path: "home") }
    var root: URL { home.appending(path: "work") }
    var other: URL { home.appending(path: "other") }
    var outside: URL { base.appending(path: "outside") }
    var trash: URL { base.appending(path: "trash") }

    /// - approves: how the stand-in person answers when a tool asks to add a folder.
    init(approves: Bool = true) throws {
        base = FileManager.default.temporaryDirectory
            .appending(path: "tools-test-\(UUID().uuidString)").resolvingSymlinksInPath()
        let home = base.appending(path: "home")
        for folder in [home.appending(path: "work"), home.appending(path: "other"), base.appending(path: "outside")] {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        approver = RecordingApprover(approves: approves)
        folders = InMemoryWorkingFolders([home.appending(path: "work")])
        workspace = FileWorkspace(
            home: home, folders: folders, approver: approver,
            changes: FileChanges(backups: base.appending(path: "history"), trash: .folder(base.appending(path: "trash"))))
    }

    /// Writes a file; paths are relative to the working folder, ~/… to the home folder.
    func write(_ path: String, _ text: String) throws {
        let url = url(path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)
    }

    func read(_ path: String) throws -> String {
        try String(contentsOf: url(path), encoding: .utf8)
    }

    func exists(_ path: String) -> Bool {
        FileManager.default.fileExists(atPath: url(path).path)
    }

    func url(_ path: String) -> URL {
        path.hasPrefix("~/") ? home.appending(path: String(path.dropFirst(2))) : root.appending(path: path)
    }

    func remove() {
        try? FileManager.default.removeItem(at: base)
    }
}
