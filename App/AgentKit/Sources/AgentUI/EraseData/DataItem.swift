public import Foundation

/// One thing "アプリのデータを消す" would remove, as the person sees it before saying yes.
public struct DataItem: Sendable, Identifiable, Equatable {
    public enum Disposal: Sendable, Equatable {
        /// Removed for good: it may hold patients' details or logins, or it can be fetched again.
        case delete
        /// Moved to the Trash: the person made it, so a mistake can be undone.
        case trash
    }

    /// Where it is.
    public enum Place: Hashable, Sendable {
        /// A file, or a folder with everything in it.
        case file(URL)
        /// Items in the login keychain. Not a file, and never removed as one: the keychain's own
        /// file holds the person's other passwords.
        case keychain
    }

    /// "会話", "定義ファイル（Agents）"
    public let name: String
    public let place: Place
    public let bytes: Int64
    public let disposal: Disposal

    public var id: Place { place }

    public init(name: String, place: Place, bytes: Int64, disposal: Disposal) {
        self.name = name
        self.place = place
        self.bytes = bytes
        self.disposal = disposal
    }
}
