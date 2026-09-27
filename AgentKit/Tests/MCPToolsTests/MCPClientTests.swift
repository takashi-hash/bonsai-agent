import Foundation
import Testing
import ToolKit

@testable import MCPTools

/// How the client talks to a server: the handshake, the list, a call, and how it gives up.
struct MCPClientTests {
    @Test func startsListsCallsAndStops() async throws {
        let client = try await FakeServer.client()
        #expect(await client.serverName == "fake")

        // The server pings before answering the first list, so the list arriving proves the answer.
        let tools = try await client.listTools()
        #expect(tools.map(\.name) == ["lookup", "add_note", "bad", "sleep"])
        let lookup = try #require(tools.first)
        #expect(lookup.readOnly && lookup.title == "用語を引く")
        #expect(
            lookup.inputSchema
                == MCPToolInfo.InputSchema(properties: ["term": .init(type: "string", description: "調べる語")], required: ["term"]))
        #expect(tools[1].readOnly == false)

        #expect(try await client.call("lookup", arguments: ["term": .string("HRL")]) == "HRL: 北陸物流株式会社")
        await #expect(throws: MCPError.toolFailed("no such tool: nope")) {
            try await client.call("nope", arguments: [:])
        }
        await client.stop()
        #expect(await client.isConnected == false)
    }

    /// On a transport that never answers, so the test does not depend on how fast the server starts.
    @Test func givesUpOnARequestNobodyAnswers() async throws {
        let client = MCPClient(transport: SilentTransport(), timeout: .seconds(1))
        await #expect(throws: MCPError.timedOut(method: "initialize", seconds: 1)) { try await client.start() }
        await client.stop()
    }

    @Test func failsWaitingRequestsWhenStopped() async throws {
        let client = try await FakeServer.client()
        let call = Task { try await client.call("sleep", arguments: ["seconds": .integer(5)]) }
        try await Task.sleep(for: .milliseconds(200))
        await client.stop()
        await #expect(throws: MCPError.disconnected("止めました")) { try await call.value }
    }
}
