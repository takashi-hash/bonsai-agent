import Foundation
import Testing

@testable import EvalKit

struct StateGraderTests {
    @Test func checksFilesFoldersAndTrash() async throws {
        let sandbox = try EvalSandbox.make(
            fixture: Fixture(files: [FixtureFile(path: "notes/todo.txt", text: "パンを買う\n", format: nil)], folders: ["archive"]))
        defer { sandbox.remove() }
        try FileManager.default.createDirectory(at: sandbox.trash, withIntermediateDirectories: true)
        try Data("x".utf8).write(to: sandbox.trash.appending(path: "old.txt"))

        let expect = StateExpectation(
            files: [FileExpectation(path: "notes/todo.txt", contains: ["パンを買う"], notContains: ["卵"])],
            exists: ["archive"], absent: ["old.txt"], trashed: ["old.txt"])
        let passing = await StateGrader.grade(expect, in: sandbox, required: true)
        #expect(passing.allSatisfy { $0.passed })

        let wrong = StateExpectation(files: [FileExpectation(path: "missing.txt", contains: ["x"])], exists: ["nope"])
        let failing = await StateGrader.grade(wrong, in: sandbox, required: true)
        #expect(failing.filter { !$0.passed }.map(\.name) == ["final missing.txt readable", "final nope exists"])
    }

    @Test func advisoryExpectationsDoNotBecomeRequired() async throws {
        let sandbox = try EvalSandbox.make(fixture: nil)
        defer { sandbox.remove() }
        let results = await StateGrader.grade(
            final: nil, advisory: StateExpectation(exists: ["nope"]), in: sandbox)
        #expect(results.map(\.required) == [false])
    }
}
