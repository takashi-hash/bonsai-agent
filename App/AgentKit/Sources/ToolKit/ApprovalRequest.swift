import Foundation

/// What a tool asks the person to allow. Each field means the same on every card, so what is said
/// about one (the card, the notice of one approved without asking) is built the same way for all.
public struct ApprovalRequest: Sendable, Codable, Equatable, Identifiable {
    /// Whether what is asked about can be taken back afterwards, as the place that asks knows it.
    /// The person may have the reversible ones approved without asking (ApprovalCenter decides);
    /// no tool reads that choice.
    public enum Reversibility: String, Sendable, Codable {
        /// It can be: a file change (in the history of changes, taken back with 元に戻す, the Trash
        /// keeping what was removed), or a request to the person's own paired Mac (it changes
        /// nothing here and can be canceled).
        case reversible
        /// It cannot: it stays beyond the conversation (a working folder added) or happens outside
        /// the app (a command, an MCP tool that writes, a web form sent).
        case irreversible
    }

    public let id: UUID
    /// What will be done, for example "作業フォルダに追加" or "ファイルを作る".
    public let action: String
    /// What it is done to, for example a folder's path.
    public let target: String
    /// More about it, for example what the tool is about to do there or which server runs it.
    public let detail: String?
    /// Why the card appears when the action alone would not be asked about, for example
    /// "ウェブページを読んだ後の変更" (a change, asked only because untrusted text came in): the card
    /// shows it as its title. Nil when the action is what is asked about.
    public let reason: String?
    public let reversibility: Reversibility

    public init(action: String, target: String, detail: String? = nil, reason: String? = nil, reversibility: Reversibility) {
        self.id = UUID()
        self.action = action
        self.target = target
        self.detail = detail
        self.reason = reason
        self.reversibility = reversibility
    }
}
