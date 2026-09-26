import FileTools
import Foundation
import Testing

struct CreateFileToolTests {
    @Test func createsANewFileWithItsFolders() async throws {
        let test = try TestWorkspace()
        defer { test.remove() }
        let reply = try await CreateFileTool(workspace: test.workspace)
            .call(args(["path": .string("notes/memo.txt"), "text": .string("会議は10時から")]))
        #expect(reply == "作成しました: notes/memo.txt（8文字）")
        #expect(try test.read("notes/memo.txt") == "会議は10時から")
    }

    @Test func neverOverwrites() async throws {
        let test = try TestWorkspace()
        defer { test.remove() }
        try test.write("memo.txt", "元の内容")
        let error = await fileError {
            try await CreateFileTool(workspace: test.workspace).call(args(["path": .string("memo.txt"), "text": .string("別")]))
        }
        guard case .alreadyExists? = error else { Issue.record("expected alreadyExists, got \(String(describing: error))"); return }
        #expect(try test.read("memo.txt") == "元の内容")
    }
}
