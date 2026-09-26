public import Foundation
import MLXLMCommon
import ToolKit

/// One chat with the model: runs one turn at a time and reports it as `AgentEvent`s.
/// It keeps the history and the KV cache, so a follow-up message only reads what is new
/// (measured: 0.5 s instead of 38 s after a 4,000-token document). Keep one Conversation per chat;
/// a new one starts from zero or from a saved history. Create it with `ModelHost.makeConversation`.
public actor Conversation: AgentConversation {
    /// ChatSession is not thread-safe and not Sendable. The actor and `isAnswering` keep it to one
    /// operation at a time (answering, or saving its cache); the marker only lets the actor call
    /// the session's async methods.
    nonisolated(unsafe) private let session: ChatSession
    private let dispatcher: ToolDispatcher
    /// The tokens one pass may write, named when a tool call was cut off there.
    private let outputLimit: Int?
    private var isAnswering = false

    /// - start: the computation to start from; the session computes only what comes after it.
    /// - history: what the model saw in an earlier run of this conversation; the first turn reads
    ///   it again (after the prelude), or from a saved cache only what is new.
    init(container: ModelContainer, setup: SessionSetup, tools: [any AgentTool], start: SessionStart, history: [HistoryEntry]) {
        self.dispatcher = ToolDispatcher(tools: tools)
        self.outputLimit = setup.parameters.maxTokens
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
        case .fresh where messages.isEmpty:
            self.session = ChatSession(
                container, instructions: setup.instructions, generateParameters: setup.parameters,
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
    /// `.finished`. One message at a time: sending during an answer fails with `AgentError.busy`.
    public nonisolated func send(_ text: String) -> AsyncThrowingStream<AgentEvent, Error> {
        AnswerStream.run { try await self.answer(text, into: $0) }
    }

    private func answer(_ text: String, into continuation: AnswerStream.Continuation) async throws {
        // ChatSession is not thread-safe; the actor plus this flag keep it to one turn at a time,
        // even though the actor can be re-entered while a turn is waiting on the model.
        guard !isAnswering else { throw AgentError.busy }
        isAnswering = true
        defer { isAnswering = false }

        session.toolDispatch = dispatcher.handler(reporting: continuation)
        let start = Date()
        var passes: [PassStats] = []
        do {
            for try await generation in session.streamDetails(to: text) {
                switch generation {
                case .chunk(let piece):
                    continuation.yield(.text(piece))
                case .info(let info):
                    passes.append(
                        PassStats(
                            cachedPromptTokens: info.cachedPromptTokenCount,
                            newPromptTokens: info.promptTokenCount,
                            generatedTokens: info.generationTokenCount))
                case .toolCall:
                    break  // the session runs it through the dispatcher and reports it there
                case .rejectedToolCall(let rejection):
                    throw AgentError.rejectedToolCall(ToolCallRejection.message(rejection, outputLimit: outputLimit))
                }
            }
        } catch let error as RejectedToolCallError {
            // The session ends the turn on a rejected call too, after the pass.
            throw AgentError.rejectedToolCall(ToolCallRejection.message(error.rejection, outputLimit: outputLimit))
        }
        continuation.yield(.finished(TurnStats(seconds: Date().timeIntervalSince(start), passes: passes)))
    }
}
