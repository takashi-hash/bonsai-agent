import AgentFiles
import ToolKit

/// One of a server's tools as an agent's tool, named `<server>-<tool>` so a child's `tools:` line
/// can name it. A call goes to the server's process (MCPClient) with the arguments as the model
/// passed them. Unless the server's file says `confirm: no` or the server marks the tool read-only,
/// the person is asked first; a refusal is not asked about again in the same answer.
public struct MCPTool: AgentTool {
    /// How much of a result goes back to the model.
    static let resultCharacters = 4_000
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

    /// "<server>-<tool>", anything in the tool's name but ASCII letters, digits, `_` and `-` made `-`.
    public static func name(server: String, tool: String) -> String {
        let safe = tool.map { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_" || $0 == "-") ? $0 : "-" }
        return "\(server)-\(String(safe))"
    }

    public func call(_ arguments: ToolArguments) async throws -> String {
        var values: [String: ToolArguments.Value] = [:]
        for parameter in parameters where parameter.isRequired || arguments.contains(parameter.name) {
            values[parameter.name] =
                switch parameter.kind {
                case .string: .string(try arguments.string(parameter.name))
                case .integer: .integer(try arguments.integer(parameter.name))
                }
        }
        if server.confirms && !info.readOnly { try await ask(about: values) }
        let text = try await client.call(info.name, arguments: values)
        guard text.count > Self.resultCharacters else { return text }
        return String(text.prefix(Self.resultCharacters)) + "…（長いので先頭だけ）"
    }

    private func ask(about values: [String: ToolArguments.Value]) async throws {
        let turn = ToolCallContext.turn
        let key = "refused-mcp:\(name)"
        guard turn?.remembers(key) != true else { throw MCPError.refused }
        let shown = values.sorted { $0.key < $1.key }.map { "\($0.key): \(Self.text(of: $0.value))" }.joined(separator: ", ")
        let request = ApprovalRequest(
            action: "MCP のツールを実行", target: "\(name)(\(shown))",
            detail: "サーバー \(server.name)（\(server.description)）。元に戻せません")
        guard await approver.requestApproval(request) else {
            turn?.remember(key)
            turn?.noteRefusal()
            throw MCPError.refused
        }
    }

    private static func text(of value: ToolArguments.Value) -> String {
        let text =
            switch value {
            case .string(let string): string
            case .integer(let number): "\(number)"
            case .number(let number): "\(number)"
            case .boolean(let flag): "\(flag)"
            case .null: "null"
            }
        return text.count > shownArgumentCharacters ? String(text.prefix(shownArgumentCharacters)) + "…" : text
    }
}
