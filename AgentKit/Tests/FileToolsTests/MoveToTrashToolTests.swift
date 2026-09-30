import FileTools
import Foundation
import Testing
import ToolKit

struct MoveToTrashToolTests {
    @Test func movesToTheTrash() async throws {
        let test = try TestWorkspace()
        defer { test.remove() }
        try test.write("old.txt", "古い")
        _ = try await MoveToTrashTool(workspace: test.workspace).call(args(["path": .string("old.txt")]))
        #expect(!test.exists("old.txt"))
        #expect(FileManager.default.fileExists(atPath: test.trash.appending(path: "old.txt").path))
    }
}
