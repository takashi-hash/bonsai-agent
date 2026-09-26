import Synchronization

/// What earlier tool calls in the same answer did that later ones must take into account. The
/// conversation makes one per answer; a tool reaches it as `ToolCallContext.turn`.
public final class TurnRecord: Sendable {
    private struct State {
        var sawUntrustedText = false
        var refusals = 0
        var remembered: Set<String> = []
    }

    private let state = Mutex(State())

    public init() {}

    /// Called by tools that bring in text nobody vetted (web pages). Such text may carry
    /// instructions the person never gave, so later changes in this answer are asked about.
    public func noteUntrustedText() {
        state.withLock { $0.sawUntrustedText = true }
    }

    public var sawUntrustedText: Bool {
        state.withLock { $0.sawUntrustedText }
    }

    /// Called when the person refused something a tool asked about (a card answered with 断る).
    /// A child agent's work that included a refusal is reported so to its parent (see ask_agent).
    public func noteRefusal() {
        state.withLock { $0.refusals += 1 }
    }

    public var refusals: Int {
        state.withLock { $0.refusals }
    }

    /// Remembers something that should not be tried again in this answer, for example a change the
    /// person refused ("refused-change:…") or a page that did not open ("failed-page:…").
    public func remember(_ key: String) {
        _ = state.withLock { $0.remembered.insert(key) }
    }

    public func remembers(_ key: String) -> Bool {
        state.withLock { $0.remembered.contains(key) }
    }
}
