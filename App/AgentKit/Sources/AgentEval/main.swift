// Agent evaluation: runs the assistant (the same one the app ships, from Agents/Assistant.swift)
// on every scenario in Evals/scenarios with the real model, grades each case, records full traces,
// and compares the run with the accepted baseline.
//
//   AgentEval [--filter TEXT] [--trials N] [--greedy] [--write-baseline]
//             [--scenarios DIR] [--out DIR] [--baseline FILE] [--model DIR]
//
// Exit status 1 when a scenario got worse than the baseline, so it can gate changes.

import AgentCore
import AgentFiles
import Agents
import Darwin
import EvalKit
import Foundation
import MCPTools

// Print each line as it happens, also when the output goes to a file or a pipe (make eval | tee).
setvbuf(stdout, nil, _IOLBF, 0)

let options = Options(CommandLine.arguments)
let startedAt = Date()
let runID = RunSetup.runID(for: startedAt)

do {
    let scenarios = try ScenarioLoader.loadAll(from: options.scenariosFolder).filter(options.includes)
    guard !scenarios.isEmpty else { Console.fail("シナリオがありません（\(options.scenarios), filter: \(options.filter ?? "-")）") }

    // The agents, skills and procedures that come with the app (every case has them), checked once.
    let builtIn = Definitions.load(from: [BuiltInDefinitions.folder])
    guard builtIn.problems.isEmpty else { Console.fail("定義ファイルの問題: \(builtIn.problems)") }
    // The MCP servers a scenario brings (MCP/<name>.md in its definitions): started at the
    // conversation start like the app does, stopped when a later case's definitions no longer name
    // them, and all of them at the end of the run.
    let servers = MCPServerRegistry()
    /// The app's definitions and the ones a scenario brought in its fixture ({definitions}/…),
    /// read at every conversation start as the app reads the person's folder (TeamSource), with
    /// the tools of the scenario's MCP servers for the children that name them. A scenario whose
    /// files have a problem fails at its setup. Nobody marks anything in an evaluation, so the
    /// parent's lists show the first by name (`listing: nil` below).
    @Sendable func source(for environment: CaseEnvironment) async throws -> TeamSource {
        let source = await TeamSource.read(personsFolder: environment.definitions, servers: servers, approver: environment.approver)
        guard source.definitions.problems.isEmpty else {
            throw AgentError.invalidRequest("定義ファイルの問題: \(source.definitions.problems)")
        }
        guard source.serverProblems.isEmpty else { throw AgentError.invalidRequest("MCP の問題: \(source.serverProblems)") }
        return source
    }

    let config = options.agentConfig()
    let host = ModelHost(config: config)
    let loadStart = Date()
    try await host.load()
    Console.modelLoaded(seconds: Date().timeIntervalSince(loadStart), scenarios: scenarios.count, trials: options.trials)
    let setups = Assistant.setupsForInspection(builtIn, listing: nil)
    let parentWithMac = Assistant.parentForInspection(builtIn, listing: nil, macs: [StartTokens.sampleMac])
    let starts = try await StartTokens.measure(setups, parentWithMac: parentWithMac, host: host)
    Console.startTokens(starts)

    let runner = ScenarioRunner(
        handover: { environment, conversation, peerMode in
            // A turn with "compact": the old conversation sums itself up, a new one starts from that.
            let team = try await source(for: environment).team(listing: nil, workspace: environment.workspace, browser: environment.browser)
            let history = try await AssistantCompactor().handover(from: conversation, history: await conversation.history(), peerMode: peerMode)
            return try await Assistant.startConversation(
                host: host, team: team, workspace: environment.workspace, browser: environment.browser, history: history,
                macs: environment.macs)
        },
        runProcedure: { environment, name, inputs in
            // A turn with "procedure": the app's runner carries the steps out in this scenario's sandbox
            // (the same workspace for the whole run); the run ends with its summary.
            let source = try await source(for: environment)
            let procedures = ProcedureRunner(
                host: host, workspace: { environment.workspace }, procedures: { source.definitions.procedures },
                team: { source.team(listing: nil, workspace: $0, browser: environment.browser) })
            for try await event in procedures.run(name, inputs: inputs) {
                if case .finished(let result) = event { return result }
            }
            throw AgentError.invalidRequest("定型処理「\(name)」が結果を返さずに終わりました")
        },
        startRequest: { environment in
            // A turn with "peerRequest": the conversation the app answers another Mac's request in.
            let team = try await source(for: environment).team(listing: nil, workspace: environment.workspace, browser: environment.browser)
            return try await Assistant.startRequestConversation(
                host: host, team: team, workspace: environment.workspace, browser: environment.browser)
        }
    ) { environment in
        // The person's conversation, with the scenario's scripted Macs to ask, as the app gives its chat the paired ones.
        let team = try await source(for: environment).team(listing: nil, workspace: environment.workspace, browser: environment.browser)
        return try await Assistant.startConversation(
            host: host, team: team, workspace: environment.workspace, browser: environment.browser, macs: environment.macs)
    }
    var results: [CaseResult] = []
    for scenario in scenarios {
        for trial in 1...options.trials {
            results.append(await runner.run(scenario, trial: trial))
            Console.caseFinished(results[results.count - 1], index: results.count, total: scenarios.count * options.trials)
        }
    }

    let setup = RunSetup.describe(config: config, options: options, setups: setups, starts: starts)
    let summary = RunSummarizer.summarize(results, runID: runID, startedAt: startedAt, setup: setup)
    let folder = options.outFolder.appending(path: runID)
    try ReportWriter.write(results, summary: summary, to: folder)
    Console.summary(summary, folder: folder)

    var regressions: [String] = []
    if let baseline = BaselineFile.load(options.baselineFile) {
        regressions = BaselineComparison.regressions(summary, baseline: baseline)
        Console.comparison(
            regressions, notInBaseline: BaselineComparison.notInBaseline(summary, baseline: baseline), baselineID: baseline.runID)
    } else {
        Console.noBaseline()
    }
    if options.writeBaseline {
        try BaselineFile.save(summaryAt: folder.appending(path: "summary.json"), to: options.baselineFile)
        Console.baselineSaved(options.baselineFile)
    }
    await servers.stopAll()
    exit(regressions.isEmpty ? 0 : 1)
} catch {
    Console.fail("\(error)")
}
