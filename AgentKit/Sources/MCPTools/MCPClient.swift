import Foundation
import ToolKit

/// Speaks MCP with one server over a transport: the handshake (`initialize`, then the
/// `initialized` notification), `tools/list` (following `nextCursor`) and `tools/call`. Answers the
/// server's `ping`, ignores its other notifications and refuses its other requests. A task of its
/// own reads the lines and matches responses to requests by id, in whatever order they come; a
/// request unanswered within `timeout` fails with MCPError.timedOut, and every waiting request
/// fails when the connection ends.
public actor MCPClient {
    public static let defaultTimeout: Duration = .seconds(60)
    /// So a server that keeps handing out cursors cannot keep the start of a conversation waiting.
    static let mostListPages = 20

    private let transport: any MCPTransport
    private let timeout: Duration
    private var nextID = 1
    private var waiting: [JSONRPC.ID: CheckedContinuation<Data, any Error>] = [:]
    private var reading: Task<Void, Never>?
    /// Set once the connection ended, with why; requests fail with it from then on.
    private var ended: MCPError?
    /// What the server called itself in the handshake.
    public private(set) var serverName: String?

    public init(transport: any MCPTransport, timeout: Duration = MCPClient.defaultTimeout) {
        self.transport = transport
        self.timeout = timeout
    }

    /// The handshake, once. The transport's server must be up.
    public func start() async throws {
        if let ended { throw ended }
        guard reading == nil else { return }
        reading = Task { await readLines() }
        let result: MCPMessages.InitializeResult = try await request(
            "initialize", params: MCPMessages.InitializeParams.ours)
        serverName = result.serverInfo?.name
        try await notify("notifications/initialized")
    }

    public var isConnected: Bool { ended == nil }

    /// Every tool the server lists, page after page.
    public func listTools() async throws -> [MCPToolInfo] {
        var tools: [MCPToolInfo] = []
        var cursor: String?
        for _ in 0..<Self.mostListPages {
            let page: MCPMessages.ListToolsResult = try await request(
                "tools/list", params: MCPMessages.ListToolsParams(cursor: cursor))
            tools += page.tools
            cursor = page.nextCursor
            if cursor == nil { break }
        }
        return tools
    }

    /// The text the tool produced (its text parts, one per line; another kind is noted).
    /// MCPError.toolFailed with that text when the server says the call failed.
    public func call(_ name: String, arguments: [String: ToolArguments.Value]) async throws -> String {
        let result: MCPMessages.CallToolResult = try await request(
            "tools/call", params: MCPMessages.CallToolParams(name: name, arguments: arguments))
        let text = result.content.map { $0.type == "text" ? $0.text ?? "" : "（画像などの出力）" }.joined(separator: "\n")
        if result.isError == true { throw MCPError.toolFailed(text) }
        return text
    }

    /// Ends the connection; waiting requests fail.
    public func stop() {
        end(with: .disconnected("止めました"))
    }

    // MARK: - Sending

    private func request<Result: Decodable>(_ method: String, params: some Encodable) async throws -> Result {
        if let ended { throw ended }
        let id = JSONRPC.ID.number(nextID)
        nextID += 1
        let line = try JSONEncoder().encode(JSONRPC.Request(id: id, method: method, params: params))
        var timer: Task<Void, Never>?
        let data: Data = try await withCheckedThrowingContinuation { continuation in
            // Registered before the line goes out, so an answer cannot slip by while sending.
            waiting[id] = continuation
            Task {
                do {
                    try await transport.send(line)
                } catch {
                    fail(id, with: (error as? MCPError) ?? .disconnected("\(error)"))
                }
            }
            timer = Task {
                do { try await Task.sleep(for: timeout) } catch { return }
                fail(id, with: .timedOut(method: method, seconds: Int(timeout.components.seconds)))
            }
        }
        timer?.cancel()
        let reply: JSONRPC.Reply<Result>
        do {
            reply = try JSONDecoder().decode(JSONRPC.Reply<Result>.self, from: data)
        } catch {
            throw MCPError.invalidMessage("\(method) の応答の形が違います")
        }
        if let error = reply.error { throw MCPError.serverError(code: error.code, message: error.message) }
        guard let result = reply.result else { throw MCPError.invalidMessage("\(method) の応答に result がありません") }
        return result
    }

    private func notify(_ method: String) async throws {
        if let ended { throw ended }
        let line = try JSONEncoder().encode(JSONRPC.Notification<MCPMessages.Empty>(method: method, params: nil))
        try await transport.send(line)
    }

    private func fail(_ id: JSONRPC.ID, with error: MCPError) {
        waiting.removeValue(forKey: id)?.resume(throwing: error)
    }

    private func end(with error: MCPError) {
        guard ended == nil else { return }
        ended = error
        reading?.cancel()
        transport.close()
        for continuation in waiting.values { continuation.resume(throwing: error) }
        waiting = [:]
    }

    // MARK: - Receiving

    private func readLines() async {
        do {
            while let line = try await transport.receive() {
                if Task.isCancelled { break }
                handle(line)
            }
            end(with: .disconnected("サーバーが接続を閉じました"))
        } catch {
            end(with: .disconnected("\(error)"))
        }
    }

    /// A line that is not JSON-RPC (a server may print something else) is ignored.
    private func handle(_ line: Data) {
        guard let head = try? JSONDecoder().decode(JSONRPC.Head.self, from: line) else { return }
        switch (head.id, head.method) {
        case (let id?, nil):
            waiting.removeValue(forKey: id)?.resume(returning: line)
        case (let id?, let method?):
            answer(id, method: method)
        default:
            break
        }
    }

    /// `ping` gets `{}`; anything else the server asks is not served.
    private func answer(_ id: JSONRPC.ID, method: String) {
        let line: Data?
        if method == "ping" {
            line = try? JSONEncoder().encode(JSONRPC.Response(id: id, result: MCPMessages.Empty()))
        } else {
            line = try? JSONEncoder().encode(
                JSONRPC.ErrorResponse(
                    id: id, error: JSONRPC.ErrorObject(code: JSONRPC.methodNotFound, message: "Method not found")))
        }
        guard let line else { return }
        Task { try? await transport.send(line) }
    }
}
