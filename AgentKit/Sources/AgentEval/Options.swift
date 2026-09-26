import AgentCore
import EvalKit
import Foundation

/// AgentEval's command-line options.
struct Options {
    var scenarios = "Evals/scenarios"
    var out = "eval-results"
    var baseline = "Evals/baseline.json"
    var filter: String?
    var trials = 1
    var greedy = false
    var writeBaseline = false
    var model: String?

    init(_ arguments: [String]) {
        var rest = arguments.dropFirst()
        func value() -> String {
            guard let next = rest.popFirst() else { Console.fail("値がありません") }
            return next
        }
        while let flag = rest.popFirst() {
            switch flag {
            case "--scenarios": scenarios = value()
            case "--out": out = value()
            case "--baseline": baseline = value()
            case "--filter": filter = value()
            case "--trials": trials = max(1, Int(value()) ?? 1)
            case "--greedy": greedy = true
            case "--write-baseline": writeBaseline = true
            case "--model": model = value()
            default: Console.fail("知らないオプション: \(flag)")
            }
        }
    }

    var scenariosFolder: URL { URL(fileURLWithPath: scenarios) }
    var outFolder: URL { URL(fileURLWithPath: out) }
    var baselineFile: URL { URL(fileURLWithPath: baseline) }

    /// Whether `--filter` selects the scenario (by part of its id or by a tag).
    func includes(_ scenario: Scenario) -> Bool {
        guard let filter else { return true }
        return scenario.id.contains(filter) || scenario.tags.contains(filter)
    }

    /// The app's settings, with the overrides given on the command line.
    func agentConfig() -> AgentConfig {
        var config = AgentConfig()
        if greedy { config.temperature = 0 }
        if let model { config.modelDirectory = URL(fileURLWithPath: model) }
        return config
    }
}
