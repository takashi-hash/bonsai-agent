/// Timing and token counts of one turn (one user message and its answer).
public struct TurnStats: Sendable, Equatable {
    public let seconds: Double
    /// One entry per generation pass. A turn that used a tool has two or more.
    public let passes: [PassStats]

    public init(seconds: Double, passes: [PassStats]) {
        self.seconds = seconds
        self.passes = passes
    }

    /// How many tokens the conversation holds after this turn: what the last pass reused, read and
    /// wrote. This is what a follow-up starts from, and what grows with every turn.
    public var contextTokens: Int {
        passes.last.map { $0.cachedPromptTokens + $0.newPromptTokens + $0.generatedTokens } ?? 0
    }
}
