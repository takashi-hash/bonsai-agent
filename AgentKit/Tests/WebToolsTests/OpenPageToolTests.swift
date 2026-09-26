import Testing
import ToolKit
import WebTools

@MainActor
struct OpenPageToolTests {
    @Test func readsTheTextAndNumbersTheElementsFormControlsFirst() async throws {
        let site = try await TestSite.start()
        defer { site.stop() }
        let reply = try await OpenPageTool(browser: site.browser).call(ToolArguments(["address": .string(site.address("index.html"))]))
        #expect(reply.hasPrefix("［ページ］文房具店（\(site.address("index.html"))）"))
        #expect(reply.contains("価格は 150 円です。"))
        #expect(reply.contains("e1 入力欄「商品を検索」"))
        #expect(reply.contains("e3 ボタン「注文する」（フォーム送信）"))
        #expect(reply.contains("e5 リンク「トップ」"))
    }

    @Test func readsLongTextInPartsWithoutLoadingAgain() async throws {
        let site = try await TestSite.start()
        defer { site.stop() }
        let tool = OpenPageTool(browser: site.browser)
        let first = try await tool.call(ToolArguments(["address": .string(site.address("long.html"))]))
        #expect(first.contains("全1500文字のうち 1〜1000文字目"))
        #expect(first.contains("（続きは start=1000 で読めます）"))
        let rest = try await tool.call(ToolArguments(["address": .string(site.address("long.html")), "start": .integer(1_000)]))
        #expect(rest.contains("1001〜1500文字目"))
    }

    /// After a button led to another page, the first address opens that page again.
    @Test func opensAnAddressAgainAfterThePageMovedOn() async throws {
        let site = try await TestSite.start()
        defer { site.stop() }
        let open = OpenPageTool(browser: site.browser)
        let index = ToolArguments(["address": .string(site.address("index.html"))])
        _ = try await open.call(index)
        _ = try await OperatePageTool(browser: site.browser).call(ToolArguments(["ref": .string("e2")]))
        #expect(try await open.call(index).contains("価格は 150 円です。"))
    }

    /// A site that does not answer is given up on quickly, and not tried again in the same answer
    /// (the model tends to retry the same address).
    @Test func givesUpOnASilentSiteAndDoesNotTryItAgain() async throws {
        let site = try await TestSite.start()
        defer { site.stop() }
        let open = OpenPageTool(browser: site.browser)
        let silent = ToolArguments(["address": .string(site.silentAddress)])
        await ToolCallContext.$turn.withValue(TurnRecord()) {
            let started = ContinuousClock.now
            await #expect(throws: WebToolError.timedOut(site.silentAddress)) { try await open.call(silent) }
            #expect(ContinuousClock.now - started < .seconds(3))
            await #expect(throws: WebToolError.failedBefore(site.silentAddress)) { try await open.call(silent) }
        }
    }

    /// Local files go through read_file, which follows the folder rules; the browser must not.
    @Test func opensOnlyWebPages() async throws {
        let site = try await TestSite.start()
        defer { site.stop() }
        await #expect(throws: WebToolError.unsupportedAddress("file:///etc/hosts")) {
            try await OpenPageTool(browser: site.browser).call(ToolArguments(["address": .string("file:///etc/hosts")]))
        }
    }
}
