import Foundation
import ToolKit
import WebKit

/// The agent's web browser: one page, kept inside the app (not Safari, so none of the person's
/// logins), and shown to the person in a panel. Opens pages, reads them with PageScripts, and
/// presses or fills their elements; sending a form is asked about first (FormSubmissionGuard), and
/// waiting for pages is PageLoader's job.
@MainActor
public final class WebBrowser {
    /// The page, for the panel that shows it.
    public let page: WebPage
    let searchEngine: SearchEngine
    let guardian: FormSubmissionGuard
    let loader: PageLoader
    /// The address the model last opened and the page it led to; while the page is still there,
    /// opening the same address again only reads on.
    private var opened: (address: String, url: URL?)?
    private var lastSnapshot: PageSnapshot?

    /// - approver: asked before the agent sends a form.
    /// - searchEngine: where search_web looks.
    public init(approver: any Approver, searchEngine: SearchEngine = .duckDuckGo, timeouts: PageTimeouts = PageTimeouts()) {
        let guardian = FormSubmissionGuard(approver: approver)
        let page = WebPage(navigationDecider: GuardedNavigation(guardian: guardian))
        self.page = page
        self.searchEngine = searchEngine
        self.guardian = guardian
        self.loader = PageLoader(page: page, timeouts: timeouts)
    }

    /// Removes what sites left in the browser: cookies (and with them logins), caches and stored
    /// data. For "アプリのデータを消す" (docs/uninstall.md).
    public static func removeSiteData() async {
        await WKWebsiteDataStore.default().removeData(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(), modifiedSince: .distantPast)
    }

    /// Opens `address` (staying on it when it is the page already open) and reads the page. An
    /// address that failed earlier in the same answer is not tried again.
    func open(_ address: String) async throws -> PageSnapshot {
        let address = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: address), let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme) else {
            throw WebToolError.unsupportedAddress(address)
        }
        let turn = ToolCallContext.turn
        guard turn?.remembers("failed-page:\(address)") != true else { throw WebToolError.failedBefore(address) }
        if page.url == nil || opened?.address != address || opened?.url != page.url {
            do {
                try await loader.load(url, address: address)
            } catch let error as WebToolError {
                turn?.remember("failed-page:\(address)")
                throw error
            }
            opened = (address, page.url)
        }
        return try await snapshot()
    }

    /// Searches with the search engine and reads the results.
    func search(_ query: String) async throws -> [SearchResult] {
        guard let url = searchEngine.url(for: query) else { throw WebToolError.unsupportedAddress(query) }
        try await loader.load(url, address: url.absoluteString)
        opened = (url.absoluteString, page.url)
        return SearchResult.list(try await run(PageScripts.searchResults, ["limit": SearchReport.resultLimit]))
    }

    /// Presses element `ref` and reads the page that follows.
    func click(_ ref: String) async throws -> PageSnapshot {
        let label = lastSnapshot?.elements.first { $0.ref == ref }?.label ?? ref
        guardian.beginAgentAction("「\(label)」を押す", in: ToolCallContext.turn, conversation: ToolCallContext.conversation)
        defer { guardian.endAgentAction() }
        await loader.markCurrentPage()
        guard try await run(PageScripts.click, ["ref": ref]) as? String == "ok" else {
            throw WebToolError.elementNotFound(ref)
        }
        try await loader.waitAfterClick { self.guardian.isAsking }
        if guardian.refusedSubmission { throw WebToolError.submissionRefused }
        return try await snapshot()
    }

    /// Puts `text` into element `ref`; returns the field's name.
    func fill(_ ref: String, with text: String) async throws -> String {
        switch try await run(PageScripts.fill, ["ref": ref, "text": text]) as? String {
        case "ok": return lastSnapshot?.elements.first { $0.ref == ref }?.label ?? ref
        case "sensitive": throw WebToolError.sensitiveField(ref)
        case "notfield": throw WebToolError.notAField(ref)
        case "nooption": throw WebToolError.noSuchOption(ref, option: text)
        default: throw WebToolError.elementNotFound(ref)
        }
    }

    /// Reads the page as it is now, numbering its elements afresh.
    func snapshot() async throws -> PageSnapshot {
        guard page.url != nil,
            let snapshot = PageSnapshot(try await run(PageScripts.snapshot, ["limit": PageReport.elementLimit]))
        else { throw WebToolError.noPage }
        lastSnapshot = snapshot
        return snapshot
    }

    private func run(_ script: String, _ arguments: [String: Any]) async throws -> Any? {
        try await page.callJavaScript(script, arguments: arguments, contentWorld: .defaultClient)
    }
}
