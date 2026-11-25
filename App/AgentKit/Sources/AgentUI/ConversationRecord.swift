public import AgentCore
public import Foundation

/// One conversation as the app keeps it: what the screen shows and what the model saw, so it can
/// be read again and, from the history, continued; for one tied to another Mac, the sessions too.
/// Saved as JSON by the app (ConversationStorage); what was added later is optional, so the files
/// written before it still load.
public struct ConversationRecord: Identifiable, Equatable, Sendable, Codable {
    public let id: UUID
    public let createdAt: Date
    public var updatedAt: Date
    var transcript: ChatTranscript
    public var history: [HistoryEntry]
    /// How many tokens the model held after the last answer; nil before the first one (and after
    /// the conversation was carried over).
    public var contextTokens: Int?
    /// The request from another Mac this conversation answers; nil for the person's own.
    var peer: PeerSession?
    /// Saved only when there are any (`asked`).
    private var askedSessions: [AskingSession]?
    /// Saved only once set (`peerMode`).
    private var peerModeSet: Bool?

    static let titleLength = 40

    private enum CodingKeys: String, CodingKey {
        case id, createdAt, updatedAt, transcript, history, contextTokens, peer
        case askedSessions = "asked"
        case peerModeSet = "peerMode"
    }

    init(
        id: UUID = UUID(), createdAt: Date = Date(), updatedAt: Date? = nil, transcript: ChatTranscript = ChatTranscript(),
        history: [HistoryEntry] = [], contextTokens: Int? = nil, peer: PeerSession? = nil
    ) {
        self.id = id
        self.createdAt = createdAt
        self.updatedAt = updatedAt ?? createdAt
        self.transcript = transcript
        self.history = history
        self.contextTokens = contextTokens
        self.peer = peer
    }

    /// The requests this conversation sent to other Macs, in the order they were asked.
    var asked: [AskingSession] {
        get { askedSessions ?? [] }
        set { askedSessions = newValue.isEmpty ? nil : newValue }
    }

    /// A reply from another Mac came into this conversation: its answers and procedures run in peer
    /// mode from then on (ConversationScope), also after it is carried over (the record stays).
    var peerMode: Bool {
        get { peerModeSet ?? false }
        set { peerModeSet = newValue ? true : nil }
    }

    /// A request from another Mac that this Mac answers: shown read-only beside the chat, never
    /// the chat's own conversation.
    var isRequest: Bool {
        peer != nil
    }

    /// The first thing that happened: the first line of what the person wrote, cut short, without
    /// the paths of dropped files in front of it, 「定型処理 name」 for a procedure they started,
    /// 「<name> からの依頼: first line」 for another Mac's request, or 「<name> への依頼: first line」
    /// when what they wrote first asked another Mac (its card follows it, without the 「@mac:…」; a
    /// card the agent's answer put there does not count); "新しい会話" before any.
    var title: String {
        let messages = transcript.messages
        let start = messages.firstIndex { message in
            switch message.kind {
            case .user, .procedure, .request: true
            case .assistant, .tool, .notice, .asked: false
            }
        }
        guard let start else { return "新しい会話" }
        let next = messages.dropFirst(start + 1).first
        let byAgent = next.map { next in asked.contains { $0.id == next.id && $0.byAgent } } ?? false
        let first = if let next, case .asked = next.kind, !byAgent { next } else { messages[start] }
        let line = first.text.split(whereSeparator: \.isNewline).first.map(String.init) ?? ""
        let title =
            switch first.kind {
            case .procedure: "定型処理 \(first.text)"
            case .request(let name): "\(name) からの依頼: \(line)"
            case .asked(let name): "\(name) への依頼: \(line)"
            default: Self.withoutLeadingPaths(line)
            }
        return title.count <= Self.titleLength ? title : String(title.prefix(Self.titleLength)) + "…"
    }

    /// The line without dropped paths in front of it (~/… or /…, in quotes when they have spaces;
    /// see FileAttachments); the line itself when nothing else is on it.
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
