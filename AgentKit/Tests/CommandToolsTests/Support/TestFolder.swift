import Foundation

/// A throwaway folder for one test: `work/`, the working folder, holds notes/a.md of three lines.
struct TestFolder {
    let root: URL
    var work: URL { root.appending(path: "work") }

    init() throws {
        root = FileManager.default.temporaryDirectory.appending(path: "command-test-\(UUID().uuidString)").resolvingSymlinksInPath()
        try FileManager.default.createDirectory(at: work.appending(path: "notes"), withIntermediateDirectories: true)
        try "1 行目\n2 行目\n3 行目\n".write(to: work.appending(path: "notes/a.md"), atomically: true, encoding: .utf8)
    }

    func remove() {
        try? FileManager.default.removeItem(at: root)
    }
}
