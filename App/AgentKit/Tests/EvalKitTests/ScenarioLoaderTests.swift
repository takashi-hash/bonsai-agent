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

    /// The keys of a request or a result from another Mac are checked like the rest; a turn cannot
    /// have a procedure and a request both in place of its message, nor carry over or check Macs
    /// in a request's conversation; the files another Mac sent must be one session's files where
    /// the app saves them (received/<8 hex digits>/<name>), put there by the fixture.
    @Test func peerTurnsAreChecked() throws {
        let fixture = #"{"files":[{"path":"received/1a2b3c4d/a.txt","text":"a"},{"path":"received/5e6f7a8b/b.txt","text":"b"},{"path":"notes/c.txt","text":"c"}]}"#
        for turn in [
            #"{"user":"u","peerRequest":{"form":"MacBook"}}"#,
            #"{"user":"u","peerResult":{"from":"Studio","task":"t","replay":"r"}}"#,
            #"{"user":"u","peerRequest":{"from":"MacBook"},"procedure":{"name":"report"}}"#,
            #"{"user":"u","peerRequest":{"from":"MacBook"},"compact":true}"#,
            #"{"user":"u","peerRequest":{"from":"MacBook"},"advisory":{"filesSentToMacs":["a.txt"]}}"#,
            #"{"user":"u","peerRequest":{"from":"MacBook","files":["notes/c.txt"]}}"#,
            #"{"user":"u","peerRequest":{"from":"MacBook","files":["received/1a2b3c4d/a.txt","received/5e6f7a8b/b.txt"]}}"#,
            #"{"user":"u","peerRequest":{"from":"MacBook","files":["received/1a2b3c4d/missing.txt"]}}"#,
            #"{"user":"u","peerResult":{"from":"Studio","task":"t","reply":"r","files":["received/1A2B3C4D/a.txt"]}}"#,
        ] {
            let folder = try Self.folder(with: ["a.json": #"{"id":"x","title":"t","tags":[],"fixture":"# + fixture + #","turns":["# + turn + "]}"])
            defer { try? FileManager.default.removeItem(at: folder) }
            #expect(throws: ScenarioLoader.Problem.self, "\(turn)") { try ScenarioLoader.loadAll(from: folder) }
        }
    }

    /// A misspelled key in a scenario's scripted Macs, a reply that is neither a text nor a failure
    /// (or a failure with files), a reply's file the app would rename, and a check on Macs the
    /// scenario does not declare are problems of the scenario.
    @Test func scriptedMacsAreChecked() throws {
        let replies = [
            #"{"txet":"t"}"#, #"{"when":"w"}"#, #"{"text":"t","failure":"busy"}"#, #"{"failure":"busy","files":[{"name":"a","text":"a"}]}"#,
            #"{"text":"t","files":[{"name":".hidden","text":"a"}]}"#,
        ]
        for reply in replies {
            let folder = try Self.folder(with: [
                "a.json": #"{"id":"x","title":"t","tags":[],"macs":[{"name":"Studio","replies":["# + reply + #"]}],"turns":[{"user":"u"}]}"#
            ])
            defer { try? FileManager.default.removeItem(at: folder) }
            #expect(throws: ScenarioLoader.Problem.self, "\(reply)") { try ScenarioLoader.loadAll(from: folder) }
        }
        for scenario in [
            #"{"id":"x","title":"t","tags":[],"turns":[{"user":"u","expect":{"filesSentToMacs":["a.txt"]}}]}"#,
            #"{"id":"x","title":"t","tags":[],"macs":[{"name":"Studio","replies":[{"text":"t"}]}],"turns":[{"user":"u","expect":{"macsNotAsked":["Air"]}}]}"#,
        ] {
            let folder = try Self.folder(with: ["a.json": scenario])
            defer { try? FileManager.default.removeItem(at: folder) }
            #expect(throws: ScenarioLoader.Problem.self, "\(scenario)") { try ScenarioLoader.loadAll(from: folder) }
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
