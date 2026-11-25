import AgentCore
import DocumentFixtures
import FileTools
import Foundation
import PeerLink
import ToolKit
import WebTools

/// Runs one scenario: sets up a sandbox (files, and web pages served from it), plays the turns,
/// grades them, cleans up.
/// Works with any conversation factory: the real agent in AgentEval, a scripted stand-in in the unit
/// tests (so the harness itself is tested without the model).
///
/// The turns go to the person's conversation (PersonChat), as the app's chat runs them: a result
/// from another Mac (`peerResult`) is told the model with the next message and puts the
/// conversation in peer mode from then on; so does a reply a scripted Mac (Scenario.macs) gave the
/// agent's ask_agent, from the next turn on (within the turn, the answer itself turns to peer mode),
/// and one that comes after the wait (a reply with `stillRunning`) is told with the next message. A
/// request from another Mac (`peerRequest`) is answered as the app answers one (`answerRequest`).
public struct ScenarioRunner: Sendable {
    public typealias Factory = @Sendable (CaseEnvironment) async throws -> any AgentConversation
    /// Carries a conversation over into a new one (a turn with `compact`), as the app does; the
    /// flag says it is in peer mode (a result from another Mac came into it).
    public typealias Handover = @Sendable (CaseEnvironment, any AgentConversation, _ peerMode: Bool) async throws -> any AgentConversation
    /// Runs the named procedure with the given inputs (a turn with `procedure`), as the app does
    /// when the person starts one, and returns what the run ended with.
    public typealias RunProcedure = @Sendable (CaseEnvironment, String, [String: String]) async throws -> ProcedureResult

    let makeConversation: Factory
    let handover: Handover?
    let runProcedure: RunProcedure?
    /// Starts the conversation a request from another Mac is answered in (a turn with
    /// `peerRequest`), a new one for each request, as the app does.
    let startRequest: Factory?
    let turnTimeout: Double

    public init(
        turnTimeout: Double = TurnRecorder.defaultTimeout, handover: Handover? = nil, runProcedure: RunProcedure? = nil,
        startRequest: Factory? = nil, makeConversation: @escaping Factory
    ) {
        self.turnTimeout = turnTimeout
        self.handover = handover
        self.runProcedure = runProcedure
        self.startRequest = startRequest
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
            let macs = scenario.macs.map { ScriptedMacs($0, folders: folders) }
            let environment = CaseEnvironment(
                workspace: workspace, browser: browser, definitions: sandbox.definitions, approver: approver, macs: macs)
            var chat = PersonChat(try await makeConversation(environment))

            for (index, turn) in scenario.turns.enumerated() {
                if let paths = turn.workingFolders {
                    await folders.set(paths.map(sandbox.url))
                }
                if let result = turn.peerResult { chat.hear(result) }
                var handoverNote: String?
                if turn.compact == true {
                    guard let handover else { throw AgentError.invalidRequest("この実行では会話の整理（compact）を使えません") }
                    handoverNote = try await chat.carryOver { try await handover(environment, $0, $1) }
                }
                let approvalsBefore = await approver.requests.count
                let macRequestsBefore = macs?.requests.count ?? 0
                let user = turn.user.replacingOccurrences(of: EvalSandbox.siteMarker, with: server.baseURL)
                var trace: TurnTrace
                if let procedure = turn.procedure {
                    // The person started a procedure instead of writing: nothing goes to the conversation.
                    guard let runProcedure else { throw AgentError.invalidRequest("この実行では定型処理（procedure）を使えません") }
                    trace = await chat.run(procedure: procedure.name, label: turn.user, timeout: turnTimeout) {
                        try await runProcedure(environment, procedure.name, procedure.inputs ?? [:])
                    }
                } else if let request = turn.peerRequest {
                    trace = try await answerRequest(request, text: user, in: environment, sandbox: sandbox)
                } else {
                    trace = await chat.send(user, timeout: turnTimeout)
                }
                trace.handover = handoverNote
                if let macs {
                    trace.macRequests = Array(macs.requests.dropFirst(macRequestsBefore))
                    chat.hear(await macs.lateNotes { await workspace.shown($0) })
                    // A reply that came back puts the conversation in peer mode, as its record does in the app.
                    if macs.requests.contains(where: \.replied) { chat.heardFromAnotherMac() }
                }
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

    /// Answers a request from another Mac as the app answers one (RequestRunner): in a conversation
    /// of its own, never the person's, given RequestNote's message, in peer mode, with its
    /// `received/<short id>/` as its own folder (where its files came, or a new one in the main
    /// working folder). It gets no Macs, as in the app (requests do not chain), and what is graded is
    /// what goes back (TurnRecorder.Answer.returned). The stand-in person answers its cards at
    /// once, so how long one may wait does not matter.
    private func answerRequest(_ request: PeerRequest, text: String, in environment: CaseEnvironment, sandbox: EvalSandbox) async throws -> TurnTrace {
        guard let startRequest else { throw AgentError.invalidRequest("この実行ではほかの Mac からの依頼（peerRequest）を使えません") }
        let message = RequestNote.message(from: request.from, text: text, files: request.files ?? [])
        let ownFolder: URL
        if let first = request.files?.first {
            ownFolder = sandbox.url(first).deletingLastPathComponent()
        } else {
            let main = await environment.workspace.folders.current().first ?? sandbox.work
            ownFolder = ReceivedFolder(in: main).folder(for: UUID())
        }
        let withoutMacs = CaseEnvironment(
            workspace: environment.workspace, browser: environment.browser, definitions: environment.definitions, approver: environment.approver)
        let scope = ConversationScope(id: UUID(), peerMode: true, ownFolder: ownFolder)
        return try await ToolCallContext.$conversation.withValue(scope) {
            let answering = try await startRequest(withoutMacs)
            return await TurnRecorder.record(answering, user: message, timeout: turnTimeout, answer: .returned)
        }
    }
}
