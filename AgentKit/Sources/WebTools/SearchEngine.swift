import Foundation

/// Where search_web looks. Results are read from DuckDuckGo's plain HTML page (no scripts, no
/// login needed); tests and evals point `address` at a local page in the same format.
public struct SearchEngine: Sendable {
    public static let duckDuckGo = SearchEngine(address: "https://html.duckduckgo.com/html/?q=")

    /// The results page, to which the encoded query is appended.
    let address: String

    public init(address: String) {
        self.address = address
    }

    func url(for query: String) -> URL? {
        guard let encoded = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) else { return nil }
        return URL(string: address + encoded)
    }
}
