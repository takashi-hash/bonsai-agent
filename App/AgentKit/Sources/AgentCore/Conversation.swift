public import Foundation
import MLXLMCommon
import ToolKit

/// One chat with the model: runs one turn at a time and reports it as `AgentEvent`s.
/// It keeps the history and the KV cache, so a follow-up message only reads what is new
/// (measured: 0.5 s instead of 38 s after a 4,000-token document). Keep one Conversation per chat;
/// a new one starts from zero or from a saved history. Create it with `ModelHost.makeConversation`.
/// A turn waits for the model first (ModelQueue): while another conversation or a procedure run
/// has it, and not inside a turn that has it (a child agent asked from a tool call). What a turn
/// hands the model, its message and each tool's result, goes through TemplateTokens.
public actor Conversation: AgentConversation {
    /// ChatSession is not thread-safe and not Sendable. The actor and `isAnswering` keep it to one
    /// operation at a time (answering, or saving its cache); the marker only lets the actor call
    /// the session's async methods.
    nonisolated(unsafe) private let session: ChatSession
    private let dispatcher: ToolDispatcher
    /// The names of its tools in the order the model was given them, named when it calls another.
    private let toolNames: [String]
    /// The tokens one pass may write, named when a tool call was cut off there.
    private let outputLimit: Int?
    private let today: (@Sendable () -> Date)?
    private let queue: ModelQueue
    private var isAnswering = false

    /// - start: the computation to start from; the session computes only what comes after it.
    /// - history: what the model saw in an earlier run of this conversation; the first turn reads
    ///   it again (after the prelude), or from a saved cache only what is new.
    /// - queue: where each turn waits for the model (`ModelHost.queue`).
    init(
        container: ModelContainer, setup: SessionSetup, tools: [any AgentTool], start: SessionStart, history: [HistoryEntry],
        queue: ModelQueue
    ) {
        self.queue = queue
        self.dispatcher = ToolDispatcher(tools: tools)
        self.toolNames = tools.map(\.name)
        self.outputLimit = setup.parameters.maxTokens
        self.today = setup.today
        let messages = HistoryMessages.messages(history)
        switch start {
        case .saved(let snapshot, let tokens):
            self.session = ChatSession(
                container, instructions: setup.instructions, promptCache: snapshot, cachedTokens: tokens,
                history: messages, generateParameters: setup.parameters, additionalContext: setup.additionalContext,
                tools: setup.tools)
        case .prelude(let prelude):
            self.session = ChatSession(
                container, instructions: setup.instructions, promptCache: prelude.copy(),
                cachedTokens: prelude.tokens, history: messages, generateParameters: setup.parameters,
                additionalContext: setup.additionalContext, tools: setup.tools)
        case .fresh:
            self.session = ChatSession(
                container, instructions: setup.instructions, history: messages, generateParameters: setup.parameters,
                additionalContext: setup.additionalContext, tools: setup.tools)
        }
    }

    /// What the session holds: the history it started from and the turns since, as the session
    /// itself keeps them (with a tool dispatcher the session hands each call straight to it and
    /// records the pass itself, so nothing is written down twice). Waits for a running turn.
    public func history() async -> [HistoryEntry] {
        HistoryMessages.entries(await session.history())
    }

    /// Writes the conversation's computation (its KV cache with the tokens it holds) to `file`, so
    /// the next run starts from it (see ModelHost.makeConversation). Hundreds of MB: done when the
    /// app quits, not after every answer. Fails while an answer is being written.
    public func saveCache(to file: URL, conversation id: String) async throws {
        guard !isAnswering else { throw AgentError.busy }
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try await session.saveConversationCache(to: file, metadata: ["conversation": id])
    }

    /// Sends a user message. The stream yields the answer as it is written and ends with
    /// `.finished`; it starts with `.waitingForModel` when the model has other work first. One
    /// message at a time: sending during an answer fails with `AgentError.busy`.
    public nonisolated func send(_ text: String) -> AsyncThrowingStream<AgentEvent, Error> {
        AnswerStream.run { try await self.answer(text, into: $0) }
    }

    private func answer(_ text: String, into continuation: AnswerStream.Continuation) async throws {
        // ChatSession is not thread-safe; the actor plus this flag keep it to one turn at a time,
        // even though the actor can be re-entered while a turn is waiting on the model.
        guard !isAnswering else { throw AgentError.busy }
        isAnswering = true
        defer { isAnswering = false }
        try await queue.run(waiting: { continuation.yield(.waitingForModel) }) {
            try await answerWithTheModel(text, into: continuation)
        }
    }

    /// The turn, once the model is free for it.
    private func answerWithTheModel(_ text: String, into continuation: AnswerStream.Continuation) async throws {
        session.toolDispatch = dispatcher.handler(reporting: continuation)
        // Called by the library between the chunks it reads, so a long read can show how far it is.
        session.generateParameters.prefill.progress = { done, total in
            continuation.yield(.reading(done: done, of: total))
        }
        let start = Date()
        var passes: [PassStats] = []
        var answer = ThinkTagFilter()
        let message = TemplateTokens.neutralized(today.map { MessageDate.line(for: $0()) + "\n" + text } ?? text)
        do {
            for try await generation in session.streamDetails(to: message) {
                switch generation {
                case .chunk(let piece):
                    let shown = answer.feed(piece)
                    if !shown.isEmpty { continuation.yield(.text(shown)) }
                case .info(let info):
                    passes.append(
                        PassStats(
                            cachedPromptTokens: info.cachedPromptTokenCount,
                            newPromptTokens: info.promptTokenCount,
                            generatedTokens: info.generationTokenCount))
                case .reasoning:
                    break  // thinking (AgentConfig.thinking) is not shown, as ThinkTagFilter did before
                case .steering:
                    break  // this session is never steered
                case .toolCall:
                    break  // the session runs it through the dispatcher and reports it there
                case .rejectedToolCall(let rejection):
                    throw ToolCallRejection.error(rejection, tools: toolNames, outputLimit: outputLimit)
                }
            }
        } catch let error as RejectedToolCallError {
            // The session ends the turn on a rejected call too, after the pass.
            throw ToolCallRejection.error(error.rejection, tools: toolNames, outputLimit: outputLimit)
        }
        let rest = answer.finish()
        if !rest.isEmpty { continuation.yield(.text(rest)) }
        continuation.yield(.finished(TurnStats(seconds: Date().timeIntervalSince(start), passes: passes)))
    }
}
