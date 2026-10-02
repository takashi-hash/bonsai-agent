import DocumentFixtures
import FileTools
import Foundation
import Testing

/// Every format the read tool claims to support, written with known text and read back.
struct DocumentReaderTests {
    @Test(arguments: DocumentFixtures.Format.allCases)
    func readsEveryFixtureFormat(_ format: DocumentFixtures.Format) async throws {
        let test = try TestWorkspace()
        defer { test.remove() }
        let url = test.root.appending(path: "sample.\(format == .text ? "txt" : format.rawValue)")
        try DocumentFixtures.write("領収書\n合計 3,480円", as: format, to: url)
        let text = try await DocumentReader.read(url)
        #expect(text.filter { !$0.isWhitespace }.contains("3,480円"), "\(format): \(text)")
    }

    @Test func spreadsheetsExplainWhatToDo() async throws {
        let test = try TestWorkspace()
        defer { test.remove() }
        try test.write("table.xlsx", "not really excel")
        do {
            _ = try await DocumentReader.read(test.root.appending(path: "table.xlsx"))
            Issue.record("expected unsupportedFormat")
        } catch FileToolError.unsupportedFormat(_, let hint) {
            #expect(hint.contains("CSV"))
        }
    }
}
