import DocumentFixtures
import Foundation
import ToolKit
import WebTools

/// A small shop and a search results page served on this Mac (no internet), and a browser that
/// opens them and gives up on silent sites after a second.
@MainActor
struct TestSite {
    static let pages = [
        "index.html": """
            <html><head><title>文房具店</title></head><body>
            <nav><a href="index.html">トップ</a></nav>
            <main><h1>ボールペン</h1><p>価格は 150 円です。</p>
            <form action="results.html" method="get"><input name="q" placeholder="商品を検索"><button type="submit">検索</button></form>
            <form action="done.html" method="post"><button type="submit">注文する</button></form>
            <input type="password" name="pw" placeholder="パスワード">
            </main></body></html>
            """,
        "results.html": "<html><head><title>検索結果</title></head><body><main><p>3件見つかりました</p></main></body></html>",
        "done.html": "<html><head><title>注文完了</title></head><body><main><p>ご注文ありがとうございました</p></main></body></html>",
        "long.html": "<html><head><title>長い記事</title></head><body><main><p>\(String(repeating: "あ", count: 1_500))</p></main></body></html>",
    ]

    /// A results page in DuckDuckGo's HTML format (one ad, which is skipped).
    static let searchResults = """
        <html><head><title>検索</title></head><body>
        <div class="result result--ad"><a class="result__a" href="https://ads.example/">広告</a></div>
        <div class="result"><a class="result__a" href="../shop/index.html">ボールペン - 文房具店</a>
        <a class="result__snippet">価格は 150 円です。</a></div>
        </body></html>
        """

    let folder: URL
    let server: FixtureWebServer
    let approver: RecordingApprover
    let browser: WebBrowser

    /// The address of a page of the shop.
    func address(_ page: String) -> String {
        "\(server.baseURL)/shop/\(page)"
    }

    /// An address on this server that never answers, like a site that is down.
    var silentAddress: String {
        "\(server.baseURL)/never-answers/index.html"
    }

    static func start(approves: Bool = true) async throws -> TestSite {
        let folder = FileManager.default.temporaryDirectory.appending(path: "web-test-\(UUID().uuidString)")
        let shop = folder.appending(path: "shop")
        try FileManager.default.createDirectory(at: shop, withIntermediateDirectories: true)
        for (name, html) in pages {
            try Data(html.utf8).write(to: shop.appending(path: name))
        }
        let search = folder.appending(path: "search")
        try FileManager.default.createDirectory(at: search, withIntermediateDirectories: true)
        try Data(searchResults.utf8).write(to: search.appending(path: "results.html"))
        let server = try await FixtureWebServer.start(serving: folder)
        let approver = RecordingApprover(approves: approves)
        let browser = WebBrowser(
            approver: approver, searchEngine: SearchEngine(address: "\(server.baseURL)/search/results.html?q="),
            timeouts: PageTimeouts(connect: .seconds(1), read: .seconds(3)))
        return TestSite(folder: folder, server: server, approver: approver, browser: browser)
    }

    func stop() {
        server.stop()
        try? FileManager.default.removeItem(at: folder)
    }
}
