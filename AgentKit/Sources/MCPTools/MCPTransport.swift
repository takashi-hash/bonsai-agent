import Foundation

/// A connection to an MCP server carrying one JSON-RPC message per line, each way. The client
/// (MCPClient) speaks the protocol; a transport only moves lines. StdioTransport, a server
/// process' standard input and output, is the one the app uses.
public protocol MCPTransport: Sendable {
    /// Writes one message (a line of JSON, without its newline).
    func send(_ line: Data) async throws

    /// The next message from the server (without its newline), or nil when the server's side ended.
    func receive() async throws -> Data?

    /// Ends the connection; a waiting `receive` returns nil.
    func close()
}
