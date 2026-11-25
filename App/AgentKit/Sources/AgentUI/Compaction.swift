public import AgentCore

/// When and how a conversation that grew long is carried over into a new one: past `limit` tokens
/// (after an answer), by `compactor` (the agent's summary; Agents' AssistantCompactor).
public struct Compaction: Sendable {
    /// Tokens the model holds before the conversation is summed up and started over. From the
    /// measurements in docs/conversations.md: writing slows from 20 tokens/s to 17 at 16k and 11 at
    /// 32k, memory grows about 90 KB a token, and the file written at quit grows with it.
    public static let defaultLimit = 20_000

    /// Where the person's choice of limit is kept (the settings window's 会話を整理する長さ).
    public static let limitKey = "compactAt"

    public let compactor: any ConversationCompacting
    private let currentLimit: @Sendable () -> Int

    public init(limit: Int = defaultLimit, compactor: any ConversationCompacting) {
        self.init(limit: { limit }, compactor: compactor)
    }

    /// - limit: read each time it is needed, so a change in the settings counts from the next answer.
    public init(limit: @escaping @Sendable () -> Int, compactor: any ConversationCompacting) {
        self.currentLimit = limit
        self.compactor = compactor
    }

    public var limit: Int { currentLimit() }
}
