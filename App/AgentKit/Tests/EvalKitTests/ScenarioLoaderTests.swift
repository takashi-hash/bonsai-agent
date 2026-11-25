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

    /// A fixture file with `copy` takes its text from a file next to the scenarios folder; a file
    /// with neither text nor copy, or a copy that is not there, is a problem of the scenario.
    @Test func aFixtureFileCanBeCopiedFromNextToTheScenarios() throws {
        let folder = try Self.folder(with: [
            "a.json": #"{"id":"x","title":"t","tags":[],"fixture":{"files":[{"path":"{definitions}/s.py","copy":"fixtures/s.py"}]},"turns":[{"user":"u"}]}"#,
        ])
        defer { try? FileManager.default.removeItem(at: folder.deletingLastPathComponent().appending(path: "fixtures")) }
        defer { try? FileManager.default.removeItem(at: folder) }
        let fixtures = folder.deletingLastPathComponent().appending(path: "fixtures")
        try FileManager.default.createDirectory(at: fixtures, withIntermediateDirectories: true)
        try Data("print(1)\n".utf8).write(to: fixtures.appending(path: "s.py"))

        let scenarios = try ScenarioLoader.loadAll(from: folder)

        #expect(scenarios.first?.fixture?.files?.first?.text == "print(1)\n")
        try FileManager.default.removeItem(at: fixtures.appending(path: "s.py"))
        #expect(throws: ScenarioLoader.Problem.self) { try ScenarioLoader.loadAll(from: folder) }
        let empty = try Self.folder(with: [
            "a.json": #"{"id":"x","title":"t","tags":[],"fixture":{"files":[{"path":"a.txt"}]},"turns":[{"user":"u"}]}"#
        ])
        defer { try? FileManager.default.removeItem(at: empty) }
        #expect(throws: ScenarioLoader.Problem.self) { try ScenarioLoader.loadAll(from: empty) }
    }

    /// The keys of a request or a result from another Mac are checked like the rest, and a turn
    /// cannot have a procedure and a request both in place of its message.
    @Test func peerTurnsAreChecked() throws {
        for turn in [
            #"{"user":"u","peerRequest":{"form":"MacBook"}}"#,
            #"{"user":"u","peerResult":{"from":"Studio","task":"t","replay":"r"}}"#,
            #"{"user":"u","peerRequest":{"from":"MacBook"},"procedure":{"name":"report"}}"#,
        ] {
            let folder = try Self.folder(with: ["a.json": #"{"id":"x","title":"t","tags":[],"turns":["# + turn + "]}"])
            defer { try? FileManager.default.removeItem(at: folder) }
            #expect(throws: ScenarioLoader.Problem.self, "\(turn)") { try ScenarioLoader.loadAll(from: folder) }
        }
    }

    /// A scenario's scripted Macs are read with their replies; a misspelled key, or a reply that
    /// is neither a text nor a failure (or a failure with files), is a problem of the scenario.
    @Test func scriptedMacsAreChecked() throws {
        let good = try Self.folder(with: [
            "a.json": #"{"id":"x","title":"t","tags":[],"macs":[{"name":"Studio","replies":[{"when":"売上","text":"合計です","files":[{"name":"a.txt","text":"a"}]},{"failure":"declined"}]}],"turns":[{"user":"u","expect":{"filesSentToMacs":["b.txt"]}}]}"#
        ])
        defer { try? FileManager.default.removeItem(at: good) }
        let scenario = try #require(try ScenarioLoader.loadAll(from: good).first)
        #expect(scenario.macs?.first?.replies.map(\.failure) == [nil, .declined])
        #expect(scenario.macs?.first?.replies.first?.files?.first?.name == "a.txt")
        #expect(scenario.turns.first?.expect?.filesSentToMacs == ["b.txt"])

        for reply in [#"{"txet":"t"}"#, #"{"when":"w"}"#, #"{"text":"t","failure":"busy"}"#, #"{"failure":"busy","files":[{"name":"a","text":"a"}]}"#] {
            let folder = try Self.folder(with: [
                "a.json": #"{"id":"x","title":"t","tags":[],"macs":[{"name":"Studio","replies":["# + reply + #"]}],"turns":[{"user":"u"}]}"#
            ])
            defer { try? FileManager.default.removeItem(at: folder) }
            #expect(throws: ScenarioLoader.Problem.self, "\(reply)") { try ScenarioLoader.loadAll(from: folder) }
        }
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
