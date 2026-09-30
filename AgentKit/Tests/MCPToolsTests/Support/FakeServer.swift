import AgentFiles
import Foundation

@testable import MCPTools

/// The small MCP server next to the tests (fake_mcp_server.py, run by /usr/bin/python3), as a
/// file would describe it. Found from this file's path, not the bundle.
enum FakeServer {
    static let script = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appending(path: "fake_mcp_server.py")

    static func definition(confirms: Bool = true) -> ServerDefinition {
        ServerDefinition(
            name: "fake", description: "テスト用のサーバー", command: ["/usr/bin/python3", script.path], confirms: confirms,
            file: URL(fileURLWithPath: "/definitions/MCP/fake.md"))
    }

    /// A client that did the handshake with a fresh server process.
    static func client() async throws -> MCPClient {
        let client = MCPClient(transport: try StdioTransport(command: definition().command), timeout: MCPClient.defaultTimeout)
        try await client.start()
        return client
    }
}
