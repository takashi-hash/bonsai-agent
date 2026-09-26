import AgentCore
import AgentFiles
import FileTools
import Foundation

/// Runs a fixed procedure (ProcedureDefinition) step by step. The app collects the files and writes
/// and checks the result itself; the model is asked only for the bounded pieces, each in a new
/// conversation with one line of instructions and no tools, so every ask starts from the cached
/// prelude and the model never holds more than one document (or the answers so far) at a time.
public struct ProcedureRunner: ProcedureRunning {
    /// Asks the model one question in a conversation of its own and returns the answer.
    typealias Ask = @Sendable (String) async throws -> String

    /// What every ask starts with: one line, the same for every ask, so its prelude is computed once.
    static let instructions = "日本語で簡潔に答える。"

    private let ask: Ask
    /// Made anew for each run, so a folder the person refused during one run is asked about again
    /// in the next, as it is in a new conversation.
    private let workspace: @Sendable () -> FileWorkspace
    /// Read at each run, so a definition file edited since the app started counts.
    private let procedures: @Sendable () -> [ProcedureDefinition]

    public init(
        host: ModelHost, workspace: @escaping @Sendable () -> FileWorkspace,
        procedures: @escaping @Sendable () -> [ProcedureDefinition]
    ) {
        self.init(ask: { try await Self.askModel(host, text: $0) }, workspace: workspace, procedures: procedures)
    }

    /// - ask: stands in for the model in tests.
    init(
        ask: @escaping Ask, workspace: @escaping @Sendable () -> FileWorkspace,
        procedures: @escaping @Sendable () -> [ProcedureDefinition]
    ) {
        self.ask = ask
        self.workspace = workspace
        self.procedures = procedures
    }

    /// Like AnswerStream: the work runs in a task, the stream ends when it returns and fails with
    /// what it throws; stopping the stream cancels the task, and with it a running ask.
    public func run(_ name: String, inputs: [String: String]) -> AsyncThrowingStream<ProcedureEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    try await perform(name, inputs: inputs, into: continuation)
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    private func perform(
        _ name: String, inputs: [String: String], into continuation: AsyncThrowingStream<ProcedureEvent, Error>.Continuation
    ) async throws {
        guard let definition = procedures().first(where: { $0.name == name }) else { throw ProcedureError.unknown(name) }
        let values = ProcedurePlaceholders.values(for: definition.inputs, given: inputs)
        let started = Date()
        var run = ProcedureRun(ask: ask, workspace: workspace())
        for (index, step) in definition.steps.enumerated() {
            try Task.checkCancellation()
            let filled = ProcedurePlaceholders.fill(step, with: values)
            continuation.yield(.stepStarted(index, detail: filled.detail))
            let stepStarted = Date()
            let progress: (String) -> Void = { continuation.yield(.progress(index, $0)) }
            switch filled {
            case .collect(let pattern): try await run.collect(pattern, progress: progress)
            case .askEachFile(let request): try await run.askEachFile(request, progress: progress)
            case .combine(let request): try await run.combine(request)
            case .write(let path): try await run.write(path)
            case .check(let contains): try await run.check(contains)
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
    /// name): 3 件を読み、月次報告-2026-09.docx を書きました（5 段、42.3 秒）. Every run reads files,
    /// as a definition starts with 集める; only some write one.
    static func summary(files: Int, written: String?, steps: Int, seconds: Double) -> String {
        let done = written.map { "\(files) 件を読み、\($0) を書きました" } ?? "\(files) 件を読みました"
        return "\(done)（\(steps) 段、\(String(format: "%.1f", seconds)) 秒）"
    }
}
