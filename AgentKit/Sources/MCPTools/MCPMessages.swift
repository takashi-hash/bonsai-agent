import ToolKit

/// The MCP messages (2025-06-18) the client sends and the results it reads: the handshake, the
/// tool list, a tool call. Only what the app uses; the rest of a message is not read.
enum MCPMessages {
    static let protocolVersion = "2025-06-18"
    static let clientName = "BonsaiAgent"
    static let clientVersion = "1"

    struct Empty: Codable, Sendable {}

    struct ClientInfo: Encodable {
        let name: String
        let version: String
    }

    struct InitializeParams: Encodable {
        let protocolVersion: String
        let capabilities: Empty
        let clientInfo: ClientInfo

        static let ours = InitializeParams(
            protocolVersion: MCPMessages.protocolVersion, capabilities: Empty(),
            clientInfo: ClientInfo(name: MCPMessages.clientName, version: MCPMessages.clientVersion))
    }

    struct ServerInfo: Decodable, Sendable {
        let name: String
        let version: String?
    }

    struct InitializeResult: Decodable {
        let protocolVersion: String
        let serverInfo: ServerInfo?
    }

    struct ListToolsParams: Encodable {
        let cursor: String?
    }

    struct ListToolsResult: Decodable {
        let tools: [MCPToolInfo]
        let nextCursor: String?
    }

    struct CallToolParams: Encodable {
        let name: String
        let arguments: [String: ToolArguments.Value]
    }

    /// One part of a call's result; only text is read (an image, audio or resource is noted).
    struct Content: Decodable {
        let type: String
        let text: String?
    }

    struct CallToolResult: Decodable {
        let content: [Content]
        let isError: Bool?
    }
}
