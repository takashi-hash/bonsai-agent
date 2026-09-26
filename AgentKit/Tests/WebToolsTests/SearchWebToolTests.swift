import Testing
import ToolKit
import WebTools

@MainActor
struct SearchWebToolTests {
    @Test func listsTheResultsWithTheirAddressesAndSkipsAds() async throws {
        let site = try await TestSite.start()
        defer { site.stop() }
        let reply = try await SearchWebTool(browser: site.browser).call(ToolArguments(["query": .string("ボールペン")]))
        #expect(reply.hasPrefix("「ボールペン」の検索結果（1件）"))
        #expect(reply.contains("1. ボールペン - 文房具店\n   \(site.address("index.html"))\n   価格は 150 円です。"))
        #expect(!reply.contains("広告"))
    }
}
