import AgentCore
import Foundation

/// Carries a long conversation over into a new one: the parent writes a summary of the conversation
/// so far, and the new conversation starts from that summary (a note in a user message, with a short
/// answer to it) and from the last turn in full when it is short. Everything before is gone from
/// the model's context afterwards; the screen keeps it. Bonsai 2's recurrent layers cannot be cut
/// back to a part of the context, so this is the one way to shorten it (docs/conversations.md).
public struct AssistantCompactor: ConversationCompacting {
    /// What the model is asked at the end of the old conversation.
    static let request = """
        ［会話の整理］ここまでの会話を、次の会話に引き継ぐために要約して。ツールは使わず、この依頼自体は書かず、この形で日本語 400 字以内:
        目的: …
        したこと: …（作った・変えたファイルはパスも）
        分かったこと: …（数字・名前・日付はそのまま）
        残っていること: …
        人の指示や好み: …
        """
    /// The last turn is kept as it was when its texts are at most this long (about 1,500 tokens).
    static let keptTurnLimit = 3_000

    public init() {}

    public func handover(from conversation: any AgentConversation, history: [HistoryEntry]) async throws -> [HistoryEntry] {
        var summary = ""
        for try await event in conversation.send(Self.request) {
            if case .text(let piece) = event { summary += piece }
        }
        return Self.history(summary: summary.trimmingCharacters(in: .whitespacesAndNewlines), lastTurn: Self.lastTurn(of: history))
    }

    /// The new conversation's start: the summary as a note, a short answer to it (the chat template
    /// wants the roles to alternate), then the last turn.
    static func history(summary: String, lastTurn: [HistoryEntry]) -> [HistoryEntry] {
        [.user("［ここまでの会話の要約。この続きとして答える］\n" + summary), .assistant("要約を確認しました。続きをどうぞ。", calls: [])]
            + lastTurn
    }

    /// The entries from the last user message on, when their texts are short; nothing otherwise
    /// (a turn that read a long document is in the summary only).
    static func lastTurn(of history: [HistoryEntry]) -> [HistoryEntry] {
        guard let start = history.lastIndex(where: { if case .user = $0 { true } else { false } }) else { return [] }
        let turn = Array(history[start...])
        return turn.reduce(0) { $0 + text(of: $1).count } <= keptTurnLimit ? turn : []
    }

    private static func text(of entry: HistoryEntry) -> String {
        switch entry {
        case .user(let text), .assistant(let text, _), .tool(let text, _): text
        }
    }
}
