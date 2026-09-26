import Foundation
import ToolKit

/// Searches the web (see SearchEngine) and returns the results as titles and addresses, so the
/// model opens a real page instead of guessing an address. The results page is shown in the panel
/// like any page. Snippets are page text, so they are untrusted like pages (see TurnRecord).
public struct SearchWebTool: AgentTool {
    let browser: WebBrowser

    public init(browser: WebBrowser) {
        self.browser = browser
    }

    public let name = "search_web"
    public let displayName = "ウェブで検索"
    public let symbol = "globe"
    public let description = "ウェブを検索して、ページの題名とアドレスの一覧を返す"
    public let parameters: [ToolParameter] = [
        .required("query", .string, "検索する言葉")
    ]

    public func call(_ arguments: ToolArguments) async throws -> String {
        let query = try arguments.string("query")
        let results = try await browser.search(query)
        ToolCallContext.turn?.noteUntrustedText()
        return SearchReport.text(results, query: query)
    }
}
