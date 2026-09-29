import AgentFiles
import Foundation
import Testing
import ToolKit

@testable import MCPTools

/// How the app's servers are started, kept and reported from their files.
struct MCPServerRegistryTests {
    let approver = RecordingApprover(approves: true)

    private func pid(of tools: [any AgentTool]) async throws -> String {
        try await #require(tools.first { $0.name == "fake-lookup" }).call(ToolArguments(["term": .string("PID")]))
    }

    @Test func givesTheToolsAndReportsWhatCannotBeUsed() async throws {
        let registry = MCPServerRegistry()
        let fake = FakeServer.definition()
        let broken = ServerDefinition(
            name: "broken", description: "ないプログラム", command: ["/no/such/server", "--x"], confirms: true,
            file: URL(fileURLWithPath: "/definitions/MCP/broken.md"))

        let result = await registry.tools(for: [broken, fake], approver: approver)

        #expect(result.tools.map(\.name) == ["fake-lookup", "fake-add_note", "fake-typed", "fake-sleep"])
        #expect(
            result.problems.map(\.description) == [
                "MCP/broken.md: 起動できません: プログラムが見つかりません: /no/such/server",
                "MCP/fake.md: ツール bad の引数 items の型 不明か複数 は使えません（JSON の型が 1 つに決まる引数だけ）",
            ])
        #expect(result.servers.map(\.definition.name) == ["broken", "fake"])
        #expect(result.servers[0].tools.isEmpty)
        #expect(result.servers[0].problem == "起動できません: プログラムが見つかりません: /no/such/server")
        #expect(result.servers[1].tools == ["fake-lookup", "fake-add_note", "fake-typed", "fake-sleep"])
        #expect(result.servers[1].problem == "ツール bad の引数 items の型 不明か複数 は使えません（JSON の型が 1 つに決まる引数だけ）")
        await registry.stopAll()
    }

    @Test func keepsAServerWhoseFileDidNotChangeAndRestartsAChangedOne() async throws {
        let registry = MCPServerRegistry()
        let fake = FakeServer.definition()
        let first = try await pid(of: await registry.tools(for: [fake], approver: approver).tools)

        let same = try await pid(of: await registry.tools(for: [fake], approver: approver).tools)
        #expect(same == first)

        let changed = FakeServer.definition(confirms: false)
        let restarted = try await pid(of: await registry.tools(for: [changed], approver: approver).tools)
        #expect(restarted != first)

        #expect(await registry.tools(for: [], approver: approver).tools.isEmpty)
        await registry.stopAll()
    }
}
