import Testing
import ToolKit
import WebTools

/// Every web tool that brings page text into the answer marks it: the text may carry instructions
/// nobody gave, so changes to existing files are then asked about (see FileAccess).
@MainActor
struct PageTextMarkingTests {
    struct Call: Sendable, CustomTestStringConvertible {
        let tool: String
        let run: @MainActor @Sendable (TestSite) async throws -> Void
        var testDescription: String { tool }
    }

    nonisolated static let calls = [
        Call(tool: "open_page") { site in
            _ = try await OpenPageTool(browser: site.browser).call(ToolArguments(["address": .string(site.address("index.html"))]))
        },
        Call(tool: "operate_page") { site in
            _ = try await OpenPageTool(browser: site.browser).call(ToolArguments(["address": .string(site.address("index.html"))]))
            _ = try await OperatePageTool(browser: site.browser).call(ToolArguments(["ref": .string("e2")]))
        },
        Call(tool: "search_web") { site in
            _ = try await SearchWebTool(browser: site.browser).call(ToolArguments(["query": .string("ボールペン")]))
        },
    ]

    @Test(arguments: calls)
    func marksTheAnswer(_ call: Call) async throws {
        let site = try await TestSite.start()
        defer { site.stop() }
        let turn = TurnRecord()
        try await ToolCallContext.$turn.withValue(turn) { try await call.run(site) }
        #expect(turn.sawText(from: .webPage))
    }
}
