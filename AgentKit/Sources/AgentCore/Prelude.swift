import MLXLMCommon

/// The start that every conversation with the same instructions and tools renders to (the system
/// prompt and the tool definitions), already run through the model. A new conversation starts
/// from a copy of it instead of reading those tokens again (the parent's are about 1,600 tokens,
/// about 14 s).
/// Never changed once built (hence Sendable): each conversation appends to its own copy.
final class Prelude: @unchecked Sendable {
    /// The tokens the cache holds, the start of every first turn.
    let tokens: [Int]
    private let cache: [KVCache]
    private let state: LMOutput.State?

    init(tokens: [Int], cache: [KVCache], state: LMOutput.State?) {
        self.tokens = tokens
        self.cache = cache
        self.state = state
    }

    /// Whether the cache holds exactly `tokens`. A session given an inconsistent prelude would
    /// quietly read the whole start again on every first turn.
    var isConsistent: Bool {
        let attentionLayers = cache.filter { !($0 is MambaCache || $0 is ArraysCache) }
        return !attentionLayers.isEmpty && attentionLayers.allSatisfy { $0.offset == tokens.count }
    }

    /// A copy for one conversation.
    func copy() -> PromptCacheSnapshot {
        PromptCacheSnapshot(cache: cache.map { $0.copy() }, state: state)
    }

    /// For saving to disk: the cache itself, not a copy.
    var snapshot: PromptCacheSnapshot {
        PromptCacheSnapshot(cache: cache, state: state)
    }
}
