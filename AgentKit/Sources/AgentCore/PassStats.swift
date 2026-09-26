/// Token counts of one generation pass.
public struct PassStats: Sendable, Codable, Equatable {
    /// Prompt tokens reused from the KV cache, not read again.
    public let cachedPromptTokens: Int
    /// Prompt tokens read in this pass.
    public let newPromptTokens: Int
    public let generatedTokens: Int

    public init(cachedPromptTokens: Int, newPromptTokens: Int, generatedTokens: Int) {
        self.cachedPromptTokens = cachedPromptTokens
        self.newPromptTokens = newPromptTokens
        self.generatedTokens = generatedTokens
    }
}
