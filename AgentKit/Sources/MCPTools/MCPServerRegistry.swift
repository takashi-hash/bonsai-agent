import AgentFiles
import ToolKit

/// The app's MCP servers, one for each file, kept running between conversations and asked at every
/// conversation start for the tools of the files as they are now. A server whose file did not
/// change is used as it is (its tools were listed when it started); a changed file, or a server
/// that went away, starts it again; a file that is gone stops it. One that cannot start or list
/// gives no tools and a problem on its file, and is tried again at the next start. One per app.
public actor MCPServerRegistry {
    /// What the library shows for one file: the server's name, the tools an agent can be given,
    /// and what is wrong (why it gives no tools, or which of its tools cannot be used).
    public typealias Status = (name: String, tools: [String], problem: String?)

    private var servers: [String: MCPServer] = [:]

    public init() {}

    /// The tools of every server that is up, in file order; the problems of the files whose
    /// servers are not, or whose tools cannot all be used; and a status per file.
    public func tools(
        for definitions: [ServerDefinition], approver: any Approver
    ) async -> (tools: [any AgentTool], problems: [DefinitionProblem], servers: [Status]) {
        let wanted = Dictionary(definitions.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })
        for (name, server) in servers {
            let running = await server.isRunning
            if wanted[name] == server.definition && running { continue }
            await server.stop()
            servers[name] = nil
        }
        var outcomes: [String: Outcome] = [:]
        await withTaskGroup(of: (String, MCPServer, Outcome).self) { group in
            for definition in definitions {
                let server = servers[definition.name] ?? MCPServer(definition: definition)
                group.addTask { (definition.name, server, await Self.startAndList(server, approver: approver)) }
            }
            for await (name, server, outcome) in group {
                outcomes[name] = outcome
                servers[name] = if case .failed = outcome { nil } else { server }
            }
        }
        var tools: [any AgentTool] = []
        var problems: [DefinitionProblem] = []
        var statuses: [Status] = []
        var names: Set<String> = []
        for definition in definitions {
            switch outcomes[definition.name] {
            case .listed(let usable, let unusable):
                var listed: [String] = []
                var wrong = unusable.map(\.description)
                for tool in usable {
                    guard names.insert(tool.name).inserted else {
                        wrong.append("ツール \(tool.name) の名前がほかのツールと同じです")
                        continue
                    }
                    tools.append(tool)
                    listed.append(tool.name)
                }
                problems += wrong.map { DefinitionProblem(file: definition.file, message: $0) }
                statuses.append((definition.name, listed, wrong.isEmpty ? nil : wrong.joined(separator: "。")))
            case .failed(let message):
                problems.append(DefinitionProblem(file: definition.file, message: message))
                statuses.append((definition.name, [], message))
            case nil:
                break  // A second file with the same name: Definitions keeps one, but be safe.
            }
        }
        return (tools, problems, statuses)
    }

    public func stopAll() async {
        for server in servers.values { await server.stop() }
        servers = [:]
    }

    private enum Outcome {
        case listed(usable: [MCPTool], unusable: [MCPError])
        case failed(String)
    }

    private static func startAndList(_ server: MCPServer, approver: any Approver) async -> Outcome {
        do {
            try await server.start()
        } catch {
            return .failed("\(error)")
        }
        do {
            let (usable, unusable) = try await server.tools(approver: approver)
            return .listed(usable: usable, unusable: unusable)
        } catch {
            await server.stop()
            return .failed("ツールの一覧を取れません: \(error)")
        }
    }
}
