import Foundation
import ToolKit

/// Presses an element of the open page, or fills it when `text` is given. After a press it returns
/// the page that follows, so the model sees the result without another call.
///
/// ref/text is also the alphabetical order, so the model writes the arguments in the order the
/// history is re-rendered in (see AgentTool.parameters).
public struct OperatePageTool: AgentTool {
    let browser: WebBrowser

    public init(browser: WebBrowser) {
        self.browser = browser
    }

    public let name = "operate_page"
    public let displayName = "ページを操作する"
    public let symbol = "cursorarrow.click"
    public let description = "開いているページの要素を押す。text を付けると入力欄に入れる"
    public let parameters: [ToolParameter] = [
        .required("ref", .string, "要素の番号（e3 など）"),
        .optional("text", .string, "入れる文字。省略すると押す"),
    ]

    public func call(_ arguments: ToolArguments) async throws -> String {
        let ref = try arguments.string("ref")
        guard arguments.contains("text") else {
            let page = try await browser.click(ref)
            ToolCallContext.turn?.noteUntrustedText()
            return PageReport.text(page, start: 0)
        }
        let text = try arguments.string("text")
        let field = try await browser.fill(ref, with: text)
        return "\(ref)「\(field)」に「\(text)」を入れました"
    }
}
