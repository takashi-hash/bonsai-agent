import Foundation

/// How file search results (by name and by content) are written back to the model: short, so they
/// read quickly. The web search has its own (WebTools SearchReport).
enum FileSearchReport {
    static let resultLimit = 20

    static func text(_ hits: [String], query: String, searchedBy: String) -> String {
        guard !hits.isEmpty else { return "「\(query)」に一致するファイルはありません（\(searchedBy)で検索）" }
        return "見つかった \(hits.count) 件:\n" + hits.map { "- " + $0 }.joined(separator: "\n")
    }

    /// About 20 characters on each side of the first match, on one line.
    static func snippet(of query: String, in text: String) -> String? {
        guard let range = text.range(of: query, options: .caseInsensitive) else { return nil }
        let start = text.index(range.lowerBound, offsetBy: -20, limitedBy: text.startIndex) ?? text.startIndex
        let end = text.index(range.upperBound, offsetBy: 20, limitedBy: text.endIndex) ?? text.endIndex
        return text[start..<end].replacingOccurrences(of: "\n", with: " ")
    }
}
