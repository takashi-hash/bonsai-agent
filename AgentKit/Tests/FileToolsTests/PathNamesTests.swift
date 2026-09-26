import FileTools
import Foundation
import Testing

/// How the paths the model writes become URLs, and how URLs are shown back to it.
struct PathNamesTests {
    let names = PathNames(home: URL(fileURLWithPath: "/Users/a"), main: URL(fileURLWithPath: "/Users/a/Documents/work"))

    @Test func pathsTheModelWrites() {
        #expect(names.url("notes/a.txt").path == "/Users/a/Documents/work/notes/a.txt")
        #expect(names.url("").path == "/Users/a/Documents/work")
        #expect(names.url("~/Desktop/b.txt").path == "/Users/a/Desktop/b.txt")
        #expect(names.url("~").path == "/Users/a")
        #expect(names.url("/Volumes/USB/c.txt").path == "/Volumes/USB/c.txt")
        #expect(names.url("../../Desktop/b.txt").path == "/Users/a/Desktop/b.txt")
    }

    @Test func pathsShownToTheModel() {
        #expect(names.shown(URL(fileURLWithPath: "/Users/a/Documents/work/notes/a.txt")) == "notes/a.txt")
        #expect(names.shown(URL(fileURLWithPath: "/Users/a/Documents/work")) == ".")
        #expect(names.shown(URL(fileURLWithPath: "/Users/a/Desktop/b.txt")) == "~/Desktop/b.txt")
        #expect(names.shown(URL(fileURLWithPath: "/Users/a")) == "~")
        #expect(names.shown(URL(fileURLWithPath: "/Volumes/USB/c.txt")) == "/Volumes/USB/c.txt")
        #expect(names.fromHome(URL(fileURLWithPath: "/Users/a/Documents/work")) == "~/Documents/work")
    }

    /// The Finder hands over dropped files as file reference URLs.
    @Test func aFileReferenceURLIsShownByItsPath() throws {
        let home = FileManager.default.temporaryDirectory.appending(path: "PathNamesTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: home) }
        let file = home.appending(path: "plan.txt")
        try Data().write(to: file)
        let reference = try #require((file as NSURL).fileReferenceURL())
        let names = PathNames(home: home, main: home.appending(path: "work"))

        #expect(names.shown(reference) == "~/plan.txt")
    }
}
