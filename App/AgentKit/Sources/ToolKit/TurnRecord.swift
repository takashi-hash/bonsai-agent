import Synchronization

/// What earlier tool calls in the same answer did that later ones must take into account. The
/// conversation makes one per answer; a tool reaches it as `ToolCallContext.turn`.
public final class TurnRecord: Sendable {
    private struct State {
        var untrustedSources: Set<UntrustedSource> = []
        var refusals = 0
        var remembered: Set<String> = []
    }

    private let state = Mutex(State())

    public init() {}

    /// Called by tools that bring in text nobody vetted: a web page, or another Mac's reply that
    /// came back as a tool's result (ask_agent). Such text may carry instructions the person never
    /// gave, so later changes in this answer are asked about; after the other Mac's text, the rest
    /// of the answer runs in peer mode (ToolCallContext.peerMode).
    public func noteUntrustedText(from source: UntrustedSource = .webPage) {
        _ = state.withLock { $0.untrustedSources.insert(source) }
    }

    public var sawUntrustedText: Bool {
        state.withLock { !$0.untrustedSources.isEmpty }
    }

    /// Whether text from `source` came into this answer.
    public func sawText(from source: UntrustedSource) -> Bool {
        state.withLock { $0.untrustedSources.contains(source) }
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
