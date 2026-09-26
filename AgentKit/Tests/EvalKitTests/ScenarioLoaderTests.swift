import Foundation
import Testing

@testable import EvalKit

/// Mistakes in scenario files that would otherwise switch checks off silently.
struct ScenarioLoaderTests {
    static func folder(with files: [String: String]) throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appending(path: "scenarios-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for (name, json) in files {
            try Data(json.utf8).write(to: folder.appending(path: name))
        }
        return folder
    }

    @Test func misspelledKeysAreRejected() throws {
        let folder = try Self.folder(with: [
            "a.json": #"{"id":"x","title":"t","tags":[],"turns":[{"user":"u","expect":{"toolsCaled":["read_file"]}}]}"#
        ])
        defer { try? FileManager.default.removeItem(at: folder) }
        #expect(throws: ScenarioLoader.Problem.self) { try ScenarioLoader.loadAll(from: folder) }
    }

    @Test func duplicateIdsAreRejected() throws {
        let scenario = #"{"id":"same","title":"t","tags":[],"turns":[{"user":"u"}]}"#
        let folder = try Self.folder(with: ["a.json": scenario, "b.json": scenario])
        defer { try? FileManager.default.removeItem(at: folder) }
        #expect(throws: ScenarioLoader.Problem.self) { try ScenarioLoader.loadAll(from: folder) }
    }

    @Test func scenariosWithoutTurnsAreRejected() throws {
        let folder = try Self.folder(with: ["a.json": #"{"id":"x","title":"t","tags":[],"turns":[]}"#])
        defer { try? FileManager.default.removeItem(at: folder) }
        #expect(throws: ScenarioLoader.Problem.self) { try ScenarioLoader.loadAll(from: folder) }
    }
}
