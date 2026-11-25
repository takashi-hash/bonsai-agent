import AgentFiles
import ToolKit

/// One of a server's tools as an agent's tool, named `<server>-<tool>` so a child's `tools:` line
/// can name it. A call goes to the server's process (MCPClient) with the arguments as the model
/// passed them. Unless the server's file says `confirm: no` or the server marks the tool read-only,
/// the person is asked first; a refusal is not asked about again in the same answer. In peer mode
/// (ToolCallContext.peerMode) `confirm: no` does not count, but a read-only tool still runs without
/// asking: it changes nothing, and what it read leaves this Mac only on the card that sends the
/// reply. The result comes back with its brackets escaped (NoteBrackets): a server may pass on a
/// page's text. So does a failure the server words (the tool's failed result, a JSON-RPC error),
/// quoted and cut like a command's error.
public struct MCPTool: AgentTool {
    /// How much of a result goes back to the model. 8,000 so a whole long record (body text and
    /// its structured data in one JSON) fits; a real one is longer than the 4,000 of a command's output.
    static let resultCharacters = 8_000
    /// How much of the server's words for a failure go back to the model, as of a command's error.
    static let failureCharacters = 1_000
    static let descriptionCharacters = 100
    /// How much of an argument the card shows.
    static let shownArgumentCharacters = 100

    public let server: ServerDefinition
    public let info: MCPToolInfo
    private let client: MCPClient
    private let approver: any Approver

    public let name: String
    public let displayName: String
    public let symbol = "server.rack"
    public let description: String
    public let parameters: [ToolParameter]

    /// Throws MCPError when a required argument cannot be passed (see MCPToolSchema).
    public init(server: ServerDefinition, info: MCPToolInfo, client: MCPClient, approver: any Approver) throws {
        self.server = server
        self.info = info
        self.client = client
        self.approver = approver
        name = Self.name(server: server.name, tool: info.name)
        displayName = info.title ?? info.name
        let firstLine = MCPToolSchema.firstLine(of: info.description ?? "", atMost: Self.descriptionCharacters)
        description = firstLine.isEmpty ? name : firstLine
        parameters = try MCPToolSchema.parameters(of: info)
    }

    /// "<server>-<tool>", anything in the tool's name that a tool's name may not have (ToolValidation) made `-`.
    public static func name(server: String, tool: String) -> String {
        let safe = tool.map { ToolValidation.isNameCharacter($0) ? $0 : "-" }
        return "\(server)-\(String(safe))"
    }

    public func call(_ arguments: ToolArguments) async throws -> String {
        var values: [String: ToolArguments.Value] = [:]
        for parameter in parameters where parameter.isRequired || arguments.contains(parameter.name) {
            values[parameter.name] =
                switch parameter.kind {
                case .string: .string(try arguments.string(parameter.name))
                case .integer: .integer(try arguments.integer(parameter.name))
                case .number: .number(try arguments.number(parameter.name))
                case .boolean: .boolean(try arguments.boolean(parameter.name))
                case .object: .object(try arguments.object(parameter.name))
                case .array: .array(try arguments.array(parameter.name))
                }
        }
        if (server.confirms || ToolCallContext.peerMode) && !info.readOnly { try await ask(about: values) }
        let result: String
        do {
            result = try await client.call(info.name, arguments: values)
        } catch MCPError.toolFailed(let failure) {
            throw MCPError.toolFailed(NoteBrackets.quoted(failure, limit: Self.failureCharacters))
        } catch MCPError.serverError(let code, let message) {
            throw MCPError.serverError(code: code, message: NoteBrackets.quoted(message, limit: Self.failureCharacters))
        }
        let text = NoteBrackets.escaped(result)
        guard text.count > Self.resultCharacters else { return text }
        return String(text.prefix(Self.resultCharacters)) + "…（長いので先頭だけ）"
    }

    private func ask(about values: [String: ToolArguments.Value]) async throws {
        let shown = values.sorted { $0.key < $1.key }.map { "\($0.key): \(Self.text(of: $0.value))" }.joined(separator: ", ")
        let request = ApprovalRequest(
            action: "MCP のツールを実行", target: "\(name)(\(shown))",
            detail: "サーバー \(server.name)（\(server.description)）。元に戻せません", reversibility: .irreversible)
        guard await approver.requestApprovalOnce(request, key: "refused-mcp:\(name)") else { throw MCPError.refused }
    }

    private static func text(of value: ToolArguments.Value) -> String {
        let text = value.text
        return text.count > shownArgumentCharacters ? String(text.prefix(shownArgumentCharacters)) + "…" : text
    }
}
