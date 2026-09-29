import AgentFiles
import ToolKit

/// One server from its file: its process (StdioTransport) and client, started once and kept; its
/// tools, listed once and kept. Starting fails with MCPError.cannotStart, whose reason ends with
/// the last of what the server wrote to its standard error.
public actor MCPServer {
    /// How much of the standard error the reason carries.
    static let reasonCharacters = 200

    public let definition: ServerDefinition
    private var client: MCPClient?
    private var listed: [MCPToolInfo]?

    public init(definition: ServerDefinition) {
        self.definition = definition
    }

    /// Whether the process is up and talking (false before `start`, and after it ended or was stopped).
    public var isRunning: Bool {
        get async { await client?.isConnected ?? false }
    }

    /// Starts the process and does the handshake; nothing when already started.
    public func start() async throws {
        guard client == nil else { return }
        let environment = Dictionary(definition.environment.map { ($0.name, $0.value) }) { _, last in last }
        let transport = try StdioTransport(command: definition.command, environment: environment)
        let client = MCPClient(transport: transport)
        do {
            try await client.start()
        } catch {
            await client.stop()
            throw MCPError.cannotStart(Self.reason(error, errors: await transport.errorOutput()))
        }
        self.client = client
    }

    /// The tools an agent can be given, and why the others cannot (one MCPError each). The server
    /// is asked once; the same list is turned into tools again for every approver.
    public func tools(approver: any Approver) async throws -> (usable: [MCPTool], unusable: [MCPError]) {
        guard let client else { throw MCPError.cannotStart("まだ起動していません") }
        let infos: [MCPToolInfo]
        if let listed {
            infos = listed
        } else {
            infos = try await client.listTools()
            listed = infos
        }
        var usable: [MCPTool] = []
        var unusable: [MCPError] = []
        for info in infos {
            do {
                usable.append(try MCPTool(server: definition, info: info, client: client, approver: approver))
            } catch let error as MCPError {
                unusable.append(error)
            }
        }
        return (usable, unusable)
    }

    public func stop() async {
        await client?.stop()
        client = nil
        listed = nil
    }

    /// "起動してすぐに終わりました: python3: can't open file …" when the server said something.
    private static func reason(_ error: any Error, errors: String) -> String {
        let what: String
        if case .disconnected = error as? MCPError {
            what = "起動してすぐに終わりました"
        } else {
            what = "\(error)"
        }
        guard let line = errors.split(whereSeparator: \.isNewline).last(where: { !$0.allSatisfy(\.isWhitespace) }) else {
            return what
        }
        return "\(what): \(MCPToolSchema.oneLine(String(line), atMost: reasonCharacters))"
    }
}
