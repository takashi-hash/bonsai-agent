import AgentCore
import Foundation

/// One conversation as the app keeps it: what the screen shows and what the model saw, so it can
/// be read again and, from the history, continued. Saved as JSON by the app (ConversationStorage).
public struct ConversationRecord: Identifiable, Equatable, Sendable, Codable {
    public let id: UUID
    public let createdAt: Date
    public var updatedAt: Date
    var transcript: ChatTranscript
    public var history: [HistoryEntry]
    /// How many tokens the model held after the last answer; nil before the first one (and after
    /// the conversation was carried over).
    public var contextTokens: Int?

    static let titleLength = 40

    init(
        id: UUID = UUID(), createdAt: Date = Date(), updatedAt: Date? = nil, transcript: ChatTranscript = ChatTranscript(),
        history: [HistoryEntry] = [], contextTokens: Int? = nil
    ) {
        self.id = id
        self.createdAt = createdAt
        self.updatedAt = updatedAt ?? createdAt
        self.transcript = transcript
        self.history = history
        self.contextTokens = contextTokens
    }

    /// The first thing the person did: the first line of what they wrote, cut short, without the
    /// paths of dropped files in front of it, or 「定型処理 name」 for a procedure they started;
    /// "新しい会話" before either.
    var title: String {
        let first = transcript.messages.first { message in
            if case .procedure = message.kind { true } else { message.kind == .user }
        }
        guard let first else { return "新しい会話" }
        let title: String
        if case .procedure = first.kind {
            title = "定型処理 \(first.text)"
        } else {
            let line = first.text.split(whereSeparator: \.isNewline).first.map(String.init) ?? ""
            title = Self.withoutLeadingPaths(line)
        }
        return title.count <= Self.titleLength ? title : String(title.prefix(Self.titleLength)) + "…"
    }

    /// The line without dropped paths in front of it (~/… or /…, in quotes when they have spaces;
    /// see ChatModel.insertPaths); the line itself when nothing else is on it.
    static func withoutLeadingPaths(_ line: String) -> String {
        var rest = Substring(line)
        while true {
            rest = rest.drop { $0 == " " }
            let quoted = rest.first == "\""
            let path = quoted ? rest.dropFirst() : rest
            guard path.hasPrefix("~/") || path.hasPrefix("/") else { break }
            guard let end = path.firstIndex(of: quoted ? "\"" : " ") else { return line }
            rest = path[path.index(after: end)...]
        }
        rest = rest.drop { $0 == " " }
        return rest.isEmpty ? line : String(rest)
    }

    public var isEmpty: Bool {
        transcript.messages.isEmpty
    }

    /// Whether the title or any message contains `text` (any case).
    func contains(_ text: String) -> Bool {
        title.localizedCaseInsensitiveContains(text)
            || transcript.messages.contains { $0.text.localizedCaseInsensitiveContains(text) }
    }
}
