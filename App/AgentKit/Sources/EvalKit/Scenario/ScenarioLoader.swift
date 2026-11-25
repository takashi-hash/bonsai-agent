import Foundation

/// Loads the scenario files of a folder, rejecting files that would silently check less than they
/// say, or run what the app never runs: unknown keys (ScenarioSchema); a turn that says things that
/// cannot all happen (Turn.conflict); parts that do not fit together, such as a check on Macs the
/// scenario does not declare or another Mac's files that are not where the app saves them
/// (Scenario.conflict); a scripted Mac's reply that is neither a text nor a failure, or names a file
/// the app would rename (MacReply.conflict); and duplicate ids.
public enum ScenarioLoader {
    public struct Problem: Error, CustomStringConvertible {
        public let file: String
        public let message: String
        public var description: String { "\(file): \(message)" }
    }

    public static func loadAll(from folder: URL) throws -> [Scenario] {
        let files = try FileManager.default
            .contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "json" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
        var scenarios: [Scenario] = []
        var ids = Set<String>()
        for file in files {
            let scenario = try load(file)
            guard ids.insert(scenario.id).inserted else {
                throw Problem(file: file.lastPathComponent, message: "id \(scenario.id) が重複しています")
            }
            scenarios.append(scenario)
        }
        return scenarios
    }

    public static func load(_ file: URL) throws -> Scenario {
        let data = try Data(contentsOf: file)
        let name = file.lastPathComponent
        if let problem = ScenarioSchema.unknownKey(in: try JSONSerialization.jsonObject(with: data)) {
            throw Problem(file: name, message: problem)
        }
        var scenario = try JSONDecoder().decode(Scenario.self, from: data)
        guard !scenario.turns.isEmpty else { throw Problem(file: name, message: "turns が空です") }
        for (index, turn) in scenario.turns.enumerated() {
            if let conflict = turn.conflict { throw Problem(file: name, message: "turns[\(index)]: \(conflict)") }
        }
        if let conflict = scenario.conflict { throw Problem(file: name, message: conflict) }
        for mac in scenario.macs ?? [] {
            for (index, reply) in mac.replies.enumerated() {
                if let conflict = reply.conflict { throw Problem(file: name, message: "macs の \(mac.name) の replies[\(index)]: \(conflict)") }
            }
        }
        // A fixture file copied from next to the scenarios is read now, so the rest sees only text.
        let base = file.deletingLastPathComponent().deletingLastPathComponent()
        let files = try scenario.fixture?.files?.map { fixtureFile in
            var fixtureFile = fixtureFile
            switch (fixtureFile.text, fixtureFile.copy) {
            case (nil, nil):
                throw Problem(file: name, message: "fixture の \(fixtureFile.path) に text か copy がありません")
            case (.some, .some):
                throw Problem(file: name, message: "fixture の \(fixtureFile.path) に text と copy の両方があります")
            case (nil, .some(let copy)):
                guard let text = try? String(contentsOf: base.appending(path: copy), encoding: .utf8) else {
                    throw Problem(file: name, message: "fixture の copy「\(copy)」が読めません（scenarios の親フォルダからのパス）")
                }
                fixtureFile.text = text
            case (.some, nil):
                break
            }
            return fixtureFile
        }
        scenario.fixture?.files = files
        return scenario
    }
}
