import Foundation

/// One result read from a search results page.
struct SearchResult: Equatable {
    let title: String
    let url: String
    let snippet: String

    /// Reads the search script's result.
    static func list(_ value: Any?) -> [SearchResult] {
        (value as? [[String: Any]] ?? []).compactMap { item in
            guard let title = item["title"] as? String, let url = item["url"] as? String, !title.isEmpty else { return nil }
            return SearchResult(title: title, url: url, snippet: item["snippet"] as? String ?? "")
        }
    }
}
