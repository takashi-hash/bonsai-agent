import Foundation

/// What a tool asks the person to allow.
public struct ApprovalRequest: Sendable, Codable, Equatable, Identifiable {
    public let id: UUID
    /// What will happen, for example "作業フォルダに追加".
    public let action: String
    /// What it happens to, for example a folder's path.
    public let target: String
    /// Why it is asked, for example what the tool is about to do.
    public let detail: String?

    public init(action: String, target: String, detail: String? = nil) {
        self.id = UUID()
        self.action = action
        self.target = target
        self.detail = detail
    }
}
