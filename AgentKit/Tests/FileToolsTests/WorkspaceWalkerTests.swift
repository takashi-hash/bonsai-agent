import Foundation
import Testing

@testable import FileTools

struct WorkspaceWalkerTests {
    /// Searching covers the working folders only; a folder inside another one is walked once.
    @Test func walksEveryWorkingFolderOnceAndNothingElse() throws {
        let test = try TestWorkspace()
        defer { test.remove() }
        try test.write("a.txt", "a")
        try test.write("inner/b.txt", "b")
        try test.write("~/other/c.txt", "c")
        try test.write("~/elsewhere/d.txt", "d")
        let found = WorkspaceWalker.items(in: [test.root, test.url("inner"), test.other]).map(\.lastPathComponent)
        #expect(found.sorted() == ["a.txt", "b.txt", "c.txt", "inner"])
    }
}
