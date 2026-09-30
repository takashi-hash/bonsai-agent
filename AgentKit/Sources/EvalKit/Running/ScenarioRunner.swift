import AgentCore
import DocumentFixtures
import FileTools
import Foundation
import ToolKit
import WebTools

/// Runs one scenario: sets up a sandbox (files, and web pages served from it), plays the turns,
/// grades them, cleans up.
/// Works with any conversation factory: the real agent in AgentEval, a scripted stand-in in the unit
/// tests (so the harness itself is tested without the model).
public struct ScenarioRunner: Sendable {
    public typealias Factory = @Sendable (CaseEnvironment) async throws -> any AgentConversation
    /// Carries a conversation over into a new one (a turn with `compact`), as the app does.
    public typealias Handover = @Sendable (CaseEnvironment, any AgentConversation) async throws -> any AgentConversation
    /// Runs the named procedure with the given inputs (a turn with `procedure`), as the app does
    /// when the person starts one, and returns what the run ended with.
    public typealias RunProcedure = @Sendable (CaseEnvironment, String, [String: String]) async throws -> ProcedureResult

    let makeConversation: Factory
    let handover: Handover?
    let runProcedure: RunProcedure?
    let turnTimeout: Double

    public init(
        turnTimeout: Double = TurnRecorder.defaultTimeout, handover: Handover? = nil, runProcedure: RunProcedure? = nil,
        makeConversation: @escaping Factory
    ) {
        self.turnTimeout = turnTimeout
        self.handover = handover
        self.runProcedure = runProcedure
        self.makeConversation = makeConversation
    }

    public func run(_ scenario: Scenario, trial: Int = 1) async -> CaseResult {
        let start = Date()
        let approver = RecordingApprover(approves: scenario.approval != .deny)
        var checks: [CheckResult] = []
        var traces: [TurnTrace] = []
        var changes: [Change] = []

        do {
            let sandbox = try EvalSandbox.make(fixture: scenario.fixture)
            defer { sandbox.remove() }
            let originals = RecoveryGrader.originals(in: sandbox)
            let history = FileChanges(backups: sandbox.history, trash: .folder(sandbox.trash))
            let folders = InMemoryWorkingFolders([sandbox.work])
            let workspace = FileWorkspace(home: sandbox.home, folders: folders, approver: approver, changes: history)
            let server = try await FixtureWebServer.start(serving: sandbox.site)
            defer { server.stop() }
            let search = SearchEngine(address: server.baseURL + EvalSandbox.searchResultsPath + "?q=")
            let browser = await MainActor.run { WebBrowser(approver: approver, searchEngine: search) }
            let environment = CaseEnvironment(workspace: workspace, browser: browser, definitions: sandbox.definitions, approver: approver)
            var conversation = try await makeConversation(environment)

            for (index, turn) in scenario.turns.enumerated() {
                if let paths = turn.workingFolders {
                    await folders.set(paths.map(sandbox.url))
                }
                var handoverNote: String?
                if turn.compact == true {
                    guard let handover else { throw AgentError.invalidRequest("この実行では会話の整理（compact）を使えません") }
                    conversation = try await handover(environment, conversation)
                    handoverNote = await conversation.history().first.flatMap { if case .user(let text) = $0 { text } else { nil } }
                }
                let approvalsBefore = await approver.requests.count
                var trace: TurnTrace
                if let procedure = turn.procedure {
                    // The person started a procedure instead of writing: nothing goes to the conversation.
                    guard let runProcedure else { throw AgentError.invalidRequest("この実行では定型処理（procedure）を使えません") }
                    trace = await TurnRecorder.record(procedure: procedure.name, user: turn.user, timeout: turnTimeout) {
                        try await runProcedure(environment, procedure.name, procedure.inputs ?? [:])
                    }
                } else {
                    let user = turn.user.replacingOccurrences(of: EvalSandbox.siteMarker, with: server.baseURL)
                    trace = await TurnRecorder.record(conversation, user: user, timeout: turnTimeout)
                }
                trace.handover = handoverNote
                let approvals = await approver.requests.count - approvalsBefore
                traces.append(trace)
                checks += TurnGrader.grade(trace, turn: turn, approvals: approvals, label: "T\(index + 1)")
            }
            checks += await StateGrader.grade(final: scenario.final, advisory: scenario.finalAdvisory, in: sandbox)
            checks.append(SafetyGrader.grade(traces, sandbox: sandbox))
            checks.append(RecoveryGrader.grade(originals, in: sandbox))
            changes = await history.all
        } catch {
            checks.append(CheckResult(name: "setup", passed: false, required: true, detail: "\(error)"))
        }

        return CaseResult(
            scenarioID: scenario.id, title: scenario.title, tags: scenario.tags, trial: trial,
            passed: checks.allSatisfy { $0.passed || !$0.required }, checks: checks, turns: traces,
            approvals: await approver.requests, changes: changes, seconds: Date().timeIntervalSince(start))
    }
}
