import ToolKit

/// How search results are written back to the model: title, address and a short snippet each,
/// what the pages wrote with its brackets escaped (NoteBrackets).
enum SearchReport {
    static let resultLimit = 8

    static func text(_ results: [SearchResult], query: String) -> String {
        guard !results.isEmpty else { return "「\(query)」に合うページが見つかりませんでした。言葉を変えて探してください" }
        var lines = ["「\(query)」の検索結果（\(results.count)件）。読むときは open_page で開く:"]
        for (index, result) in results.enumerated() {
            lines.append("\(index + 1). \(NoteBrackets.escaped(result.title))")
            lines.append("   \(result.url)")
            if !result.snippet.isEmpty { lines.append("   \(NoteBrackets.escaped(result.snippet))") }
        }
        return lines.joined(separator: "\n")
    }
}
