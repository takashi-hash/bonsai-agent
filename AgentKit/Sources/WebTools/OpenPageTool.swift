import Foundation
import ToolKit

/// Opens a web page and returns its text in parts (like read_file) with the elements that can be
/// operated. Asking again for the same address with `start` reads on without loading again.
/// Page text is untrusted: it is recorded in the answer's TurnRecord (see FileAccess).
public struct OpenPageTool: AgentTool {
    let browser: WebBrowser

    public init(browser: WebBrowser) {
        self.browser = browser
    }

    public let name = "open_page"
    public let displayName = "ページを開く"
    public let symbol = "safari"
    public let description = "ウェブページを開いて、本文と操作できる要素を返す"
    public let parameters: [ToolParameter] = [
        .required("address", .string, "ページの URL。ユーザーが書いたとおりに"),
        .optional("start", .integer, "本文を何文字目から読むか。同じページの続きを読むときに使う"),
    ]

    public func call(_ arguments: ToolArguments) async throws -> String {
        let address = try arguments.string("address")
        let start = max(0, try arguments.integer("start", default: 0))
        let page = try await browser.open(address)
        ToolCallContext.turn?.noteUntrustedText()
        return PageReport.text(page, start: start)
    }
}
