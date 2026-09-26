import Foundation
import Testing

@testable import FileTools

struct TrashBinTests {
    @Test func aFolderTrashKeepsBothWhenNamesClash() throws {
        let test = try TestWorkspace()
        defer { test.remove() }
        let bin = TrashBin.folder(test.trash)
        var places: [String] = []
        for _ in 0..<2 {
            try test.write("old.txt", "古い")
            places.append(try bin.discard(test.url("old.txt")).lastPathComponent)
        }
        #expect(places == ["old.txt", "old 2.txt"])
        #expect(!test.exists("old.txt"))
    }

    @Test func freeNamesCountUpLikeFinder() throws {
        let test = try TestWorkspace()
        defer { test.remove() }
        #expect(TrashBin.freeName(for: "a.txt", in: test.root).lastPathComponent == "a.txt")
        try test.write("a.txt", "x")
        #expect(TrashBin.freeName(for: "a.txt", in: test.root).lastPathComponent == "a 2.txt")
        try test.write("folder/inner.txt", "x")
        #expect(TrashBin.freeName(for: "folder", in: test.root).lastPathComponent == "folder 2")
    }
}
