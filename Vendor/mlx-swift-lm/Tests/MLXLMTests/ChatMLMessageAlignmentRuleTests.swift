// BEGIN local addition 5 (Bonsai Agent, see Vendor/README.md)

import Foundation
import Testing

@testable import MLXLMCommon

/// Unit tests for the ChatML message-alignment rule. The rule is pure, so the splice contract
/// is verified without a model or a tokenizer.
@Suite
struct ChatMLMessageAlignmentRuleTests {

    private static let start = 1, end = 2, assistant = 3, toolCallEnd = 4, newline = 5
    private let rule = ChatMLMessageAlignmentRule(
        startToken: start, endToken: end, assistantToken: assistant, toolCallEndToken: toolCallEnd)

    // Messages as the template renders them: <|im_start|>role … <|im_end|>\n
    private static let system = [start, 10, 11, end, newline]
    private static let user = [start, 12, 13, end, newline]
    /// The assistant's tool call as the template writes it back.
    private static let canonicalCall = [start, assistant, 20, 21, 22, 23, toolCallEnd, end, newline]
    /// The same call as the model generated it: other tokens inside, ending at <|im_end|>.
    private static let generatedCall = [start, assistant, 20, 22, 21, 23, toolCallEnd, end]
    private static let toolResult = [start, 12, 30, 31, end, newline]
    private static let generationPrompt = [start, assistant, 40]

    private func turn(_ prompt: [Int], uncommitted: [Int] = []) -> PromptCacheTurn {
        PromptCacheTurn(promptTokens: prompt, isToolResultContinuation: true, previousGenerationUncommittedTokens: uncommitted)
    }

    private func cache(_ tokens: [Int]) -> PromptCacheState {
        PromptCacheState(cachedTokens: tokens, processedTokenCount: tokens.count, mainCacheIsAligned: true, isTrimmable: false)
    }

    @Test func `splices the tool result after the generated call`() {
        let ledger = Self.system + Self.user + Self.generatedCall
        let render = Self.system + Self.user + Self.canonicalCall + Self.toolResult + Self.generationPrompt
        let suffixStart = Self.system.count + Self.user.count + Self.canonicalCall.count - 1  // the "\n" after <|im_end|>

        let decision = rule.reuse(turn: turn(render), cache: cache(ledger))

        #expect(decision == .appendSuffix(suffixStart: suffixStart, representedTokens: ledger + render[suffixStart...]))
    }

    /// After a splice the ledger keeps the generated call; the next user turn still aligns.
    @Test func `keeps aligning on the turns after a splice`() {
        let answer = [Self.start, Self.assistant, 50, 51, Self.end]
        let ledger = Self.system + Self.user + Self.generatedCall + [Self.newline] + Self.toolResult + answer
        let canonicalAnswer = [Self.start, Self.assistant, 50, 51, Self.end, Self.newline]
        let render = Self.system + Self.user + Self.canonicalCall + Self.toolResult + canonicalAnswer + Self.user + Self.generationPrompt
        let suffixStart = render.count - Self.user.count - Self.generationPrompt.count - 1

        let decision = rule.reuse(turn: turn(render), cache: cache(ledger))

        #expect(decision == .appendSuffix(suffixStart: suffixStart, representedTokens: ledger + render[suffixStart...]))
    }

    @Test func `feeds the render's <|im_end|> when generation stopped at the call's end`() {
        let stoppedEarly = Array(Self.generatedCall.dropLast())  // ends at </tool_call>
        let ledger = Self.system + Self.user + stoppedEarly
        let render = Self.system + Self.user + Self.canonicalCall + Self.toolResult + Self.generationPrompt
        let endIndex = Self.system.count + Self.user.count + Self.canonicalCall.count - 2

        let decision = rule.reuse(turn: turn(render), cache: cache(ledger))

        #expect(decision == .appendSuffix(suffixStart: endIndex, representedTokens: ledger + render[endIndex...]))
        // A speculative iterator can leave the sampled <|im_end|> uncommitted: it is fed with the suffix too.
        let speculative = rule.reuse(turn: turn(render, uncommitted: [Self.end]), cache: cache(ledger))
        #expect(speculative == .appendSuffix(suffixStart: endIndex, representedTokens: ledger + render[endIndex...]))
    }

    @Test func `declines when the plain prefix rule applies or a user message differs`() {
        let ledger = Self.system + Self.user + Array(Self.canonicalCall.dropLast())
        let render = Self.system + Self.user + Self.canonicalCall + Self.toolResult + Self.generationPrompt
        #expect(rule.reuse(turn: turn(render), cache: cache(ledger)) == nil)

        let otherUser = [Self.start, 12, 99, Self.end, Self.newline]
        let changed = Self.system + otherUser + Self.canonicalCall + Self.toolResult + Self.generationPrompt
        #expect(rule.reuse(turn: turn(changed), cache: cache(Self.system + Self.user + Self.generatedCall)) == nil)
    }
}

// END local addition 5
