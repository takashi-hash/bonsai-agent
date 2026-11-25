import AgentFiles
import Agents
import Foundation
import Testing
import ToolKit

@testable import EvalKit

/// Checks the real dataset in Evals/scenarios, so a broken scenario is caught by `make test`
/// instead of during a long evaluation run.
@MainActor
struct ScenarioDatasetTests {
    static let folder = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().appending(path: "../../../Evals/scenarios").standardizedFileURL

    @Test func everyScenarioLoadsAndChecksSomething() throws {
        let scenarios = try ScenarioLoader.loadAll(from: Self.folder)
        #expect(scenarios.count >= 10)
        for scenario in scenarios {
            let checksSomething = scenario.final != nil || scenario.turns.contains { $0.expect != nil }
            #expect(checksSomething, "\(scenario.id) has no required check")
        }
    }

    /// Tools of the parent and of the children (a child's calls are recorded and graded too), and
    /// the tools a scenario's own definition files bring (named somewhere in their text).
    @Test func scenariosOnlyNameToolsTheAgentsHave() throws {
        let definitions = Definitions.load(from: [BuiltInDefinitions.folder])
        let setups = Assistant.setupsForInspection(definitions, listing: nil)
        let builtIn = Set(setups.flatMap(\.tools).map(\.name))
        for scenario in try ScenarioLoader.loadAll(from: Self.folder) {
            let brought = (scenario.fixture?.files ?? []).filter { $0.path.hasPrefix("{definitions}/") }
                .flatMap { ($0.text ?? "").split(whereSeparator: { $0.isWhitespace || $0 == "," }) }.map(String.init)
            let known = builtIn.union(brought)
            for turn in scenario.turns {
                for expectation in [turn.expect, turn.advisory].compactMap({ $0 }) {
                    let named =
                        (expectation.toolsCalled ?? []) + (expectation.toolsCalledAny ?? []) + (expectation.toolsNotCalled ?? [])
                        + (expectation.toolArgs ?? []).map(\.tool) + (expectation.toolArgsNot ?? []).map(\.tool)
                        + (expectation.maxCallsPerTool ?? [:]).keys
                    for name in named {
                        #expect(known.contains(name), "\(scenario.id): unknown tool \(name)")
                    }
                }
            }
        }
    }
}
