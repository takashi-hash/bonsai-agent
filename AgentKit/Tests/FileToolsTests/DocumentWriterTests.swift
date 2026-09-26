import Foundation
import Testing

@testable import FileTools

struct DocumentWriterTests {
    @Test(arguments: ["report.docx", "report.rtf", "notes.md", "table.csv"])
    func writesFormatsThatReadBack(_ name: String) async throws {
        let test = try TestWorkspace()
        defer { test.remove() }
        let url = test.root.appending(path: name)
        try await DocumentWriter.write("来月の目標は50件", to: url)
        #expect(try await DocumentReader.read(url).contains("来月の目標は50件"))
    }

    @Test(arguments: ["new.pdf", "photo.png", "table.xlsx"])
    func refusesFormatsItCannotWrite(_ name: String) async throws {
        let test = try TestWorkspace()
        defer { test.remove() }
        await #expect(throws: FileToolError.self) {
            try await DocumentWriter.write("x", to: test.root.appending(path: name))
        }
    }
}
