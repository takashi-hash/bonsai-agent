import AgentCore
import AgentFiles
import FileTools
import Foundation

/// Runs a fixed procedure (ProcedureDefinition) step by step. The app collects the files and writes
/// and checks the result itself; the model is asked only for the bounded pieces, each in a new
/// conversation with one line of instructions and no tools, so every ask starts from the cached
/// prelude and the model never holds more than one document (or the answers so far) at a time.
/// A 子に頼む step asks a child agent instead (ChildAsk), in a conversation of its own with its tools.
/// A run has the model from its first step to its end (ModelQueue): other work waits for the whole
/// run, and the asks and children inside it do not wait for it.
public struct ProcedureRunner: ProcedureRunning {
    /// Asks the model one question in a conversation of its own and returns the answer.
    typealias Ask = @Sendable (String) async throws -> String
    /// Asks a child agent one task on the run's workspace, passing on what it does as progress
    /// lines, and returns its report.
    typealias AskAgent = @Sendable (
        _ name: String, _ task: String, _ workspace: FileWorkspace, _ progress: @escaping @Sendable (String) -> Void
    ) async throws -> String

    /// What every ask starts with: one line, the same for every ask, so its prelude is computed once.
    static let instructions = "日本語で簡潔に答える。"

    private let ask: Ask
    private let askAgent: AskAgent
    private let queue: ModelQueue
    /// Made anew for each run, so a folder the person refused during one run is asked about again
    /// in the next, as it is in a new conversation.
    private let workspace: @Sendable () -> FileWorkspace
    /// Read at each run, so a definition file edited since the app started counts.
    private let procedures: @Sendable () -> [ProcedureDefinition]

    /// - team: the children a 子に頼む step can ask, as they fit a run's workspace (Assistant.team).
    public init(
        host: ModelHost, workspace: @escaping @Sendable () -> FileWorkspace,
        procedures: @escaping @Sendable () -> [ProcedureDefinition], team: @escaping @Sendable (FileWorkspace) -> Team
    ) {
        self.init(
            ask: { try await Self.askModel(host, text: $0) }, askAgent: ChildAsk.make(host: host, team: team), queue: host.queue,
            workspace: workspace, procedures: procedures)
    }

    /// - ask, askAgent: stand in for the model and the children in tests.
    /// - queue: where a run waits for the model (`ModelHost.queue`).
    init(
        ask: @escaping Ask, askAgent: @escaping AskAgent, queue: ModelQueue = ModelQueue(),
        workspace: @escaping @Sendable () -> FileWorkspace, procedures: @escaping @Sendable () -> [ProcedureDefinition]
    ) {
        self.ask = ask
        self.askAgent = askAgent
        self.queue = queue
        self.workspace = workspace
        self.procedures = procedures
    }

    /// Stopping the stream cancels the run (also while it waits for the model), and with it a
    /// running ask (AnswerStream).
    public func run(_ name: String, inputs: [String: String]) -> AsyncThrowingStream<ProcedureEvent, Error> {
        AnswerStream.run { continuation in
            try await queue.run { try await perform(name, inputs: inputs, into: continuation) }
        }
    }

    private func perform(
        _ name: String, inputs: [String: String], into continuation: AsyncThrowingStream<ProcedureEvent, Error>.Continuation
    ) async throws {
        guard let definition = procedures().first(where: { $0.name == name }) else { throw ProcedureError.unknown(name) }
        let values = ProcedurePlaceholders.values(for: definition.inputs, given: inputs)
        let started = Date()
        var run = ProcedureRun(ask: ask, askAgent: askAgent, workspace: workspace())
        for (index, step) in definition.steps.enumerated() {
            try Task.checkCancellation()
            let filled = ProcedurePlaceholders.fill(step, with: values)
            continuation.yield(.stepStarted(index, detail: filled.detail))
            let stepStarted = Date()
            let progress: @Sendable (String) -> Void = { continuation.yield(.progress(index, $0)) }
            switch filled {
            case .collect(let pattern): try await run.collect(pattern, progress: progress)
            case .askEachFile(let request): try await run.askEachFile(request, progress: progress)
            case .combine(let request): try await run.combine(request)
            case .askAgent(let name, let request): try await run.askAgent(name, request, progress: progress)
            case .write(let path): try await run.write(path)
            case .check(let contains): try await run.check(contains)
            case .verify(let requirement): try await run.verify(requirement)
            }
            continuation.yield(.stepFinished(index, seconds: Date().timeIntervalSince(stepStarted)))
        }
        let seconds = Date().timeIntervalSince(started)
        let summary = Self.summary(
            files: run.files.count, written: run.written?.path, steps: definition.steps.count, seconds: seconds)
        continuation.yield(.finished(ProcedureResult(summary: summary, outputs: run.outputs, seconds: seconds)))
    }

    /// A new conversation for each ask, so nothing from an earlier ask stays in the model's context.
    private static func askModel(_ host: ModelHost, text: String) async throws -> String {
        let conversation = try await host.makeConversation(instructions: instructions)
        var answer = ""
        for try await event in conversation.send(text) {
            if case .text(let piece) = event { answer += piece }
        }
        return answer.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// One line for the person, what the run did (the card and the note to the model carry the
    /// name): 3 件を読み、月次報告-2026-09.docx を書きました（5 段、42.3 秒）. A run that started with
    /// 子に頼む read no files and says nothing about them; only some runs write a file.
    static func summary(files: Int, written: String?, steps: Int, seconds: Double) -> String {
        let done =
            switch (files > 0, written) {
            case (true, let written?): "\(files) 件を読み、\(written) を書きました"
            case (true, nil): "\(files) 件を読みました"
            case (false, let written?): "\(written) を書きました"
            case (false, nil): "終わりました"
            }
        return "\(done)（\(steps) 段、\(String(format: "%.1f", seconds)) 秒）"
    }
}
