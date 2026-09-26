import Foundation
import Testing

@testable import FileTools

struct TextFileTests {
    @Test func keepsTheEncodingItWasReadWith() throws {
        let test = try TestWorkspace()
        defer { test.remove() }
        let url = test.root.appending(path: "sjis.txt")
        try "日本語のメモ".data(using: .shiftJIS)!.write(to: url)
        var file = try TextFile.read(url)
        #expect(file.encoding == .shiftJIS)
        file.text += "\n追記"
        try file.write(to: url)
        #expect(String(data: try Data(contentsOf: url), encoding: .shiftJIS) == "日本語のメモ\n追記")
    }

    @Test func refusesBinaryFiles() throws {
        let test = try TestWorkspace()
        defer { test.remove() }
        let url = test.root.appending(path: "blob.bin")
        try Data([0x50, 0x4B, 0x00, 0x03, 0x00, 0xFF]).write(to: url)
        #expect(throws: FileToolError.self) { try TextFile.read(url) }
    }
}
