// BEGIN local addition 5 (Bonsai Agent, see Vendor/README.md)

/// Cache-reuse rule for the ChatML frame (`<|im_start|>role … <|im_end|>`, the Qwen 3.5 and
/// xml_function tool syntaxes): reuses the cache when a cold chat-template render differs from
/// the ledger only inside assistant messages.
///
/// The live cache holds each assistant message as the model generated it; the template writes
/// it back from its parsed form (a tool call's arguments in the template's order and spelling,
/// values re-serialized), so the two token streams can stop being prefix-equivalent inside such a
/// message. A model whose recurrent layers cannot be rewound (Mamba, gated delta nets) would then
/// pay a full rebuild — first when the tool result comes back, and again on every later turn,
/// because the ledger keeps the generated form. This rule aligns the two streams message by
/// message: every user, system and tool message must be the same in both, an assistant message
/// may differ, and the render's tokens after the ledger's last assistant message (the tool
/// results, the next user message, the generation prompt) are appended onto the cache, which
/// keeps representing the model's own path.
///
/// It declines whenever the plain prefix rule applies, so the common case is unchanged.
struct ChatMLMessageAlignmentRule: PromptCacheReuseRule {
    /// `<|im_start|>`, which opens every message.
    let startToken: Int
    /// `<|im_end|>`, which closes every message the template renders.
    let endToken: Int
    /// The `assistant` role token that follows `<|im_start|>` in an assistant message.
    let assistantToken: Int
    /// `</tool_call>`, the last generated token when generation stopped at the call's end
    /// instead of at `<|im_end|>`.
    let toolCallEndToken: Int

    init(startToken: Int, endToken: Int, assistantToken: Int, toolCallEndToken: Int) {
        self.startToken = startToken
        self.endToken = endToken
        self.assistantToken = assistantToken
        self.toolCallEndToken = toolCallEndToken
    }

    /// Fails when the tokenizer lacks the ChatML control tokens, in which case the model is not
    /// running this frame and the standard rules apply unchanged.
    init?(tokenizer: any Tokenizer) {
        guard let start = tokenizer.convertTokenToId("<|im_start|>"),
            let end = tokenizer.convertTokenToId("<|im_end|>"),
            let assistant = tokenizer.convertTokenToId("assistant"),
            let toolCallEnd = tokenizer.convertTokenToId("</tool_call>"),
            Set([start, end, assistant, toolCallEnd]).count == 4
        else { return nil }
        self.init(startToken: start, endToken: end, assistantToken: assistant, toolCallEndToken: toolCallEnd)
    }

    func reuse(turn: PromptCacheTurn, cache: PromptCacheState) -> PromptCacheReuseDecision? {
        let render = turn.promptTokens
        let ledger = cache.cachedTokens
        guard !ledger.isEmpty,
            cache.mainCacheIsAligned,
            !turn.carriesNewMedia,
            !turn.carriesAttentionMask,
            !turn.carriesPreparedMedia,
            // The plain prefix rule handles a render that extends the ledger as it is.
            !render.starts(with: ledger)
        else { return nil }

        let renderMessages = messages(in: render)
        let ledgerMessages = messages(in: ledger)
        guard let last = ledgerMessages.last, last.isAssistant,
            renderMessages.count >= ledgerMessages.count
        else { return nil }

        // Every message before the last one must match, unless both are the assistant's.
        for (mine, theirs) in zip(ledgerMessages.dropLast(), renderMessages) {
            let same = ledger[mine.range].elementsEqual(render[theirs.range])
            guard same || (mine.isAssistant && theirs.isAssistant) else { return nil }
        }

        // The render's version of the generated message must be closed by <|im_end|>: the tokens
        // after it are what the cache has not seen.
        let rendered = renderMessages[ledgerMessages.count - 1]
        guard rendered.isAssistant, let end = render[rendered.range].firstIndex(of: endToken) else { return nil }

        let suffixStart: Int
        let uncommitted = turn.previousGenerationUncommittedTokens
        if uncommitted.isEmpty, ledger.last == endToken {
            // The generated message ended at <|im_end|>, which the cache holds.
            suffixStart = render.index(after: end)
        } else if uncommitted == [endToken] {
            // The final speculative sample is the <|im_end|>, not yet in the cache.
            suffixStart = end
        } else if uncommitted.isEmpty, ledger.last == toolCallEndToken {
            // Generation stopped at </tool_call>; the render's <|im_end|> is fed as well.
            suffixStart = end
        } else {
            return nil
        }
        guard suffixStart < render.endIndex else { return nil }

        let represented = ledger + render[suffixStart...]
        let draftCanContinue =
            !turn.usesSpeculativeDecoding
            || cache.speculativeReuseCapability.canContinueWithoutRebuild
        return draftCanContinue
            ? .appendSuffix(suffixStart: suffixStart, representedTokens: represented)
            : .appendSuffixToMain(suffixStart: suffixStart, representedTokens: represented)
    }

    /// One message of a token stream: from its `<|im_start|>` up to the next one (anything
    /// before the first `<|im_start|>` counts as a message of its own).
    private struct Message {
        let range: Range<Int>
        let isAssistant: Bool
    }

    private func messages(in tokens: [Int]) -> [Message] {
        var starts = tokens.indices.filter { tokens[$0] == startToken }
        if starts.first != 0 { starts.insert(0, at: 0) }
        return starts.indices.map { i in
            let start = starts[i]
            let end = i + 1 < starts.count ? starts[i + 1] : tokens.endIndex
            let isAssistant = tokens[start] == startToken && start + 1 < end && tokens[start + 1] == assistantToken
            return Message(range: start ..< end, isAssistant: isAssistant)
        }
    }
}

// END local addition 5
