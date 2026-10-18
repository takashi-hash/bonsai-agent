public import Foundation

/// One thing "アプリのデータを消す" would remove, as the person sees it before saying yes.
public struct DataItem: Sendable, Identifiable, Equatable {
    public enum Disposal: Sendable, Equatable {
        /// Removed for good: it may hold patients' details or logins, or it can be fetched again.
        case delete
        /// Moved to the Trash: the person made it, so a mistake can be undone.
        case trash
    }

    /// "会話", "定義ファイル（Agents）"
    public let name: String
    /// Where it is (for a folder, the folder).
    public let location: URL
    public let bytes: Int64
    public let disposal: Disposal

    public var id: URL { location }

    public init(name: String, location: URL, bytes: Int64, disposal: Disposal) {
        self.name = name
        self.location = location
        self.bytes = bytes
        self.disposal = disposal
    }
}
