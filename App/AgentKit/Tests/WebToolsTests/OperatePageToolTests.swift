import Testing
import ToolKit
import WebKit
import WebTools

@MainActor
struct OperatePageToolTests {
    static func open(_ site: TestSite) async throws {
        _ = try await OpenPageTool(browser: site.browser).call(ToolArguments(["address": .string(site.address("index.html"))]))
    }

    @Test func fillsAFieldAndPressesTheButtonThatSearches() async throws {
        let site = try await TestSite.start()
        defer { site.stop() }
        try await Self.open(site)
        let operate = OperatePageTool(browser: site.browser)
        #expect(try await operate.call(ToolArguments(["ref": .string("e1"), "text": .string("ボールペン")])) == "e1「商品を検索」に「ボールペン」を入れました")
        let results = try await operate.call(ToolArguments(["ref": .string("e2")]))
        #expect(results.contains("3件見つかりました"))
        #expect(await site.approver.requests.isEmpty)
    }

    /// Sending a form (ordering, posting) waits for the person; when they refuse, nothing is sent,
    /// and pressing again in the same answer is refused without asking again. WebKit decides
    /// outside the tool's task; the card still belongs to the tool's conversation.
    @Test func asksBeforeSendingAFormAndSendsNothingWhenRefused() async throws {
        let site = try await TestSite.start(approves: false)
        defer { site.stop() }
        try await Self.open(site)
        let turn = TurnRecord()
        let conversation = UUID()
        await ToolCallContext.$conversation.withValue(ConversationScope(id: conversation)) {
            await ToolCallContext.$turn.withValue(turn) {
                for _ in 0..<2 {
                    await #expect(throws: WebToolError.submissionRefused) {
                        try await OperatePageTool(browser: site.browser).call(ToolArguments(["ref": .string("e3")]))
                    }
                }
            }
        }
        #expect(await site.approver.requests.map(\.detail) == ["「注文する」を押す"])
        #expect(await site.approver.requests.map(\.reversibility) == [.irreversible])
        #expect(await site.approver.conversations == [conversation])
        #expect(turn.refusals == 1)
        #expect(site.browser.page.title == "文房具店")
    }

    @Test func neverTypesPasswords() async throws {
        let site = try await TestSite.start()
        defer { site.stop() }
        try await Self.open(site)
        await #expect(throws: WebToolError.sensitiveField("e4")) {
            try await OperatePageTool(browser: site.browser).call(ToolArguments(["ref": .string("e4"), "text": .string("secret")]))
        }
    }
}
