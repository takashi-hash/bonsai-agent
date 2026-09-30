import DocumentFixtures
import FileTools
import Foundation
import Testing
import ToolKit

struct SearchFileContentsToolTests {
    @Test func findsFilesByWhatTheySayWithASnippet() async throws {
        let test = try TestWorkspace()
        defer { test.remove() }
        try test.write("notes/meeting.txt", "議題は駐車場の利用ルール")
        let reply = try await SearchFileContentsTool(workspace: test.workspace).call(args(["query": .string("駐車場")]))
        #expect(reply.contains("notes/meeting.txt"))
        #expect(reply.contains("駐車場の利用ルール"))
    }

    @Test func looksInsideWordFilesToo() async throws {
        let test = try TestWorkspace()
        defer { test.remove() }
        try DocumentFixtures.write("今月の売上は42万円", as: .docx, to: test.root.appending(path: "docs/report.docx"))
        let reply = try await SearchFileContentsTool(workspace: test.workspace).call(args(["query": .string("売上")]))
        #expect(reply.contains("docs/report.docx"))
    }

    @Test func saysWhenNothingMatches() async throws {
        let test = try TestWorkspace()
        defer { test.remove() }
        try test.write("a.txt", "x")
        let reply = try await SearchFileContentsTool(workspace: test.workspace).call(args(["query": .string("存在しない言葉")]))
        #expect(reply.contains("一致するファイルはありません"))
    }

    /// A link can lead anywhere (FileAccess looks through none): what it points at is not searched.
    @Test func doesNotReadThroughALink() async throws {
        let test = try TestWorkspace()
        defer { test.remove() }
        let secret = test.outside.appending(path: "secret.txt")
        try Data("金庫の番号は 4182".utf8).write(to: secret)
        try FileManager.default.createSymbolicLink(at: test.url("memo.txt"), withDestinationURL: secret)
        let reply = try await SearchFileContentsTool(workspace: test.workspace).call(args(["query": .string("金庫")]))
        #expect(reply.contains("一致するファイルはありません"))
    }
}
