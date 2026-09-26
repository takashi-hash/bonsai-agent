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

    static let titleLength = 40

    init(
        id: UUID = UUID(), createdAt: Date = Date(), updatedAt: Date? = nil, transcript: ChatTranscript = ChatTranscript(),
        history: [HistoryEntry] = []
    ) {
        self.id = id
        self.createdAt = createdAt
        self.updatedAt = updatedAt ?? createdAt
        self.transcript = transcript
        self.history = history
    }

    /// The first line of the first thing the person wrote, cut short; "新しい会話" before that.
    var title: String {
        guard let first = transcript.messages.first(where: { $0.kind == .user }) else { return "新しい会話" }
        let line = first.text.split(whereSeparator: \.isNewline).first.map(String.init) ?? ""
        return line.count <= Self.titleLength ? line : String(line.prefix(Self.titleLength)) + "…"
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
