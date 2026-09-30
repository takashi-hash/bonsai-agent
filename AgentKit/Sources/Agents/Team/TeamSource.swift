import AgentFiles
import FileTools
import Foundation
import MCPTools
import ToolKit
import WebTools

/// What a conversation start reads before a team is made: the definition files (the app's own and
/// the person's) and the tools of the MCP servers they name. The app and the agent evals both read
/// through here and make their teams from it, so what is evaluated is what ships.
public struct TeamSource: Sendable {
    public let definitions: Definitions
    /// The MCP servers' tools, for the children that name them in their `tools`.
    public let serverTools: [any AgentTool]
    /// Each server as it is now: the tools it offers, or why it could not be asked.
    public let servers: [MCPServerStatus]
    /// The servers that did not start and the tools that cannot be used, by their files.
    public let serverProblems: [DefinitionProblem]

    /// - Parameters: nothing read yet when left out.
    public init(
        definitions: Definitions = Definitions(), serverTools: [any AgentTool] = [], servers: [MCPServerStatus] = [],
        serverProblems: [DefinitionProblem] = []
    ) {
        self.definitions = definitions
        self.serverTools = serverTools
        self.servers = servers
        self.serverProblems = serverProblems
    }

    /// Reads the app's definitions and the ones in `folder` (a file there replaces the app's with
    /// the same name), and has `registry` start the MCP servers they name, keeping the ones that
    /// already run.
    /// - approver: asked before an MCP tool that does more than read runs.
    public static func read(
        personsFolder folder: URL, servers registry: MCPServerRegistry, approver: any Approver
    ) async -> TeamSource {
        let definitions = Definitions.load(from: [BuiltInDefinitions.folder, folder])
        let mcp = await registry.tools(for: definitions.servers, approver: approver)
        return TeamSource(definitions: definitions, serverTools: mcp.tools, servers: mcp.servers, serverProblems: mcp.problems)
    }

    /// The team on this workspace and browser: the definitions checked against the parent's tools,
    /// the commands of the definition files and the servers' tools (Assistant.team).
    public func team(listing: Listing?, workspace: FileWorkspace, browser: WebBrowser) -> Team {
        Assistant.team(definitions, listing: listing, workspace: workspace, browser: browser, extra: serverTools)
    }

    /// The team as it would be in a conversation, on tools that are read, not run: which
    /// definitions fit and why the others do not (the ライブラリ window between conversations).
    @MainActor
    public func teamForInspection(listing: Listing?) -> Team {
        Assistant.teamForInspection(definitions, listing: listing, extra: serverTools)
    }
}
