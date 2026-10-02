/// The "tokens" entry in a saved cache's metadata: the exact tokens the cache holds, as numbers
/// joined by commas. The session writes it for a conversation's cache (saveConversationCache) and
/// PreludeStore for a prelude's; both are read back here.
enum SavedTokens {
    static let key = "tokens"

    static func metadata(_ tokens: [Int]) -> [String: String] {
        [key: tokens.map(String.init).joined(separator: ",")]
    }

    static func read(_ metadata: [String: String]) -> [Int]? {
        metadata[key]?.split(separator: ",").compactMap { Int($0) }
    }
}
