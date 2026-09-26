import FileTools
import Foundation
import Testing

struct ReadFileToolTests {
    @Test func readsASliceAndSaysWhereToContinue() async throws {
        let test = try TestWorkspace()
        defer { test.remove() }
        try test.write("long.txt", String(repeating: "あ", count: 2_500))
        let tool = ReadFileTool(workspace: test.workspace)

        let first = try await tool.call(args(["path": .string("long.txt")]))
        #expect(first.contains("全2500文字のうち 1〜1000文字目"))
        #expect(first.contains("start=1000"))

        let middle = try await tool.call(args(["path": .string("long.txt"), "start": .integer(100), "stop": .integer(150)]))
        #expect(middle.contains("101〜150文字目"))
        #expect(middle.contains("start=150"))

        let last = try await tool.call(args(["path": .string("long.txt"), "start": .integer(2_000)]))
        #expect(last.contains("2001〜2500文字目"))
        #expect(!last.contains("start="))
    }

    @Test func refusesBadRangesAndMissingFiles() async throws {
        let test = try TestWorkspace()
        defer { test.remove() }
        try test.write("long.txt", String(repeating: "あ", count: 2_500))
        let tool = ReadFileTool(workspace: test.workspace)
        #expect(await fileError { try await tool.call(args(["path": .string("long.txt"), "start": .integer(9_999)])) } == .invalidRange("long.txt", total: 2_500))
        #expect(await fileError { try await tool.call(args(["path": .string("none.txt")])) } == .notFound("none.txt"))
    }
}
