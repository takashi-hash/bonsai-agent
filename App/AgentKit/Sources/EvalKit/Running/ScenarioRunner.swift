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
/// The turns go to the person's conversation, in a conversation scope of its own as the app's
/// chat runs them (ChatModel): a result from another Mac (`peerResult`) is told the model with the
/// next message and puts the conversation in peer mode from then on; so does a reply a scripted Mac
/// (Scenario.macs) gave the agent's ask_agent, from the next turn on (within the turn, the answer
/// itself turns to peer mode). A request from another Mac (`peerRequest`) is answered as the app
/// answers one (RequestRunner): in a new conversation, given as RequestNote's message, in peer
/// mode, with the request's `received/<short id>/` as its own folder.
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
            var conversation = try await makeConversation(environment)
            // The person's conversation: its id files the cards, and peer mode holds from the first
            // result from another Mac on.
            let chat = UUID()
            var peerMode = false
            // What the model is told in front of the next message (ChatModel's notes).
            var notes: [String] = []

            for (index, turn) in scenario.turns.enumerated() {
                if let paths = turn.workingFolders {
                    await folders.set(paths.map(sandbox.url))
                }
                if let result = turn.peerResult {
                    notes += [
                        AskingNote.request(to: result.from, task: result.task),
                        AskingNote.result(from: result.from, reply: result.reply, files: []),
                    ]
                    peerMode = true
                }
                var handoverNote: String?
                if turn.compact == true {
                    guard let handover else { throw AgentError.invalidRequest("この実行では会話の整理（compact）を使えません") }
                    conversation = try await handover(environment, conversation, peerMode)
                    handoverNote = await conversation.history().first.flatMap { if case .user(let text) = $0 { text } else { nil } }
                }
                let approvalsBefore = await approver.requests.count
                let macRequestsBefore = macs?.requests.count ?? 0
                let user = turn.user.replacingOccurrences(of: EvalSandbox.siteMarker, with: server.baseURL)
                let chatScope = ConversationScope(id: chat, peerMode: peerMode)
                var trace: TurnTrace
                if let procedure = turn.procedure {
                    // The person started a procedure instead of writing: nothing goes to the conversation.
                    guard let runProcedure else { throw AgentError.invalidRequest("この実行では定型処理（procedure）を使えません") }
                    trace = await ToolCallContext.$conversation.withValue(chatScope) {
                        await TurnRecorder.record(procedure: procedure.name, user: turn.user, timeout: turnTimeout) {
                            try await runProcedure(environment, procedure.name, procedure.inputs ?? [:])
                        }
                    }
                } else if let request = turn.peerRequest {
                    // Another Mac's request: a conversation of its own, never the person's. The
                    // stand-in person answers its cards at once, so how long one may wait does not matter.
                    // Its own folder is where its files came, or a new one, as the app gives each request.
                    guard let startRequest else { throw AgentError.invalidRequest("この実行ではほかの Mac からの依頼（peerRequest）を使えません") }
                    let message = RequestNote.message(from: request.from, text: user, files: request.files ?? [])
                    let ownFolder =
                        request.files?.first.map { sandbox.url($0).deletingLastPathComponent() }
                        ?? ReceivedFileWriter(folder: sandbox.work).folder(for: UUID())
                    let scope = ConversationScope(id: UUID(), peerMode: true, ownFolder: ownFolder)
                    trace = try await ToolCallContext.$conversation.withValue(scope) {
                        let answering = try await startRequest(environment)
                        return await TurnRecorder.record(answering, user: message, timeout: turnTimeout)
                    }
                } else {
                    // Each note on a line of its own in front of the person's text, as the chat sends them.
                    let message = notes.map { $0 + "\n" }.joined() + user
                    notes = []
                    trace = await ToolCallContext.$conversation.withValue(chatScope) {
                        await TurnRecorder.record(conversation, user: message, timeout: turnTimeout)
                    }
                }
                trace.handover = handoverNote
                trace.macRequests = Array((macs?.requests ?? []).dropFirst(macRequestsBefore))
                // A reply that came back puts the conversation in peer mode, as its record does in the app.
                if trace.macRequests.contains(where: \.replied) { peerMode = true }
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
