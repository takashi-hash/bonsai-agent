import AgentCore
import AgentFiles
import AgentUI
import Agents
import FileTools
import Foundation
import MCPTools
import Synchronization
import ToolKit
import WebTools

/// The one place that decides what the app is made of: which agents, which folders, who approves,
/// where the history of changes goes, which browser, what runs the procedures.
@MainActor
enum Composition {
    /// Model settings (model folder, thinking, sampling). See AgentConfig.
    static let host = ModelHost(config: AgentConfig())

    /// Where the agent may change things without asking. The person edits the list at the top of the
    /// window; it is saved between launches.
    static let workingFolders = WorkingFolderList(WorkingFolderStorage.load(), onChange: WorkingFolderStorage.save)

    /// Changing something outside the working folders, and sending a web form, wait here until the
    /// person answers on screen.
    static let approvals = ApprovalCenter()

    /// The agent's web browser, inside the app (none of Safari's logins). The window shows its page.
    static let browser = WebBrowser(approver: approvals)

    /// Every change the agent makes, so the person can take it back: copies of edited files are kept
    /// in the library's History, deleted things go to the Trash.
    static let changes = FileChanges(backups: LibraryFolder.url.appending(path: "History"), trash: .system)

    /// The conversations, shown in the sidebar; the chat moves between them. Saved as they change
    /// (ConversationStorage), the one shown last opening again at launch.
    static let conversations = ConversationList(
        records: ConversationStorage.load(), currentID: ConversationStorage.lastID, onChange: ConversationStorage.apply)

    /// Files dropped on the conversation or pasted into the composer are named the way the tools
    /// name paths for the model (PathNames): relative inside the main working folder, ~/… in home.
    static let attachments = FileAttachments { file in
        PathNames(home: .homeDirectory, main: workingFolders.folders[0]).shown(file)
    }

    /// A conversation past this many tokens is summed up by the model and started over from the
    /// summary (Compaction, AssistantCompactor). The default comes from the measurements in
    /// docs/conversations.md; `defaults write … compactAt N` sets another one (for trying it out).
    static let compaction = Compaction(
        limit: UserDefaults.standard.object(forKey: "compactAt") as? Int ?? Compaction.defaultLimit, compactor: AssistantCompactor())

    /// The person's own agents, skills and procedures: the library's Agents/<name>.md,
    /// Skills/<name>/SKILL.md and Procedures/<name>.md (a file here replaces the app's own one with
    /// the same name), and which agents and skills the parent's lists show; that choice is saved
    /// between launches.
    static let agents = AgentDirectory(folder: LibraryFolder.url, onListingChange: ListingStorage.save) { await reloadDefinitions() }

    /// The MCP servers of the definition files (MCP/<name>.md): started at a conversation start,
    /// kept running between conversations, and asked again at every start for the tools the
    /// children that name them get. Stopped when the app quits (saveForQuit).
    static let servers = MCPServerRegistry()

    /// The definitions read last, at a conversation start or when the person asked in the
    /// ライブラリ window (with their marks for the parent's lists, nil until they mark any, and the
    /// MCP servers' tools): the ones the window shows. The runner takes the procedure to run and
    /// the children it may ask from here, so 実行 runs what the person is looking at.
    nonisolated private static let loaded = Mutex<(definitions: Definitions, listing: Listing?, serverTools: [any AgentTool])>(
        (Definitions(), nil, []))

    /// The definitions the running conversation started with: it keeps them until the next one
    /// starts, and the ライブラリ window says when the files have changed since.
    private static var started = Definitions()

    /// Carries out the fixed procedures (Procedures/<name>.md, the app's own and the person's) step
    /// by step, asking the model only for the short pieces and a child agent where a step says so;
    /// only the person starts one, from the ライブラリ window or with "/name". Each run gets a
    /// workspace of its own (see startConversation), on the same folders, approvals and history as
    /// the conversations', and the children as they fit that workspace.
    static let procedures: ProcedureRunner = {
        // Bound here, on the main actor: the runner's closures may not reach the statics themselves.
        let folders = workingFolders, approver = approvals, history = changes, pages = browser
        return ProcedureRunner(
            host: host, workspace: { FileWorkspace(home: .homeDirectory, folders: folders, approver: approver, changes: history) },
            procedures: { loaded.withLock { $0.definitions.procedures } },
            team: { workspace in
                let (definitions, listing, serverTools) = loaded.withLock { $0 }
                return Assistant.team(definitions, listing: listing, workspace: workspace, browser: pages, extra: serverTools)
            })
    }()

    /// The parent agent is defined in Agents/Assistant.swift, its children, skills and procedures in
    /// definition files, read again at every conversation start, with the person's choice of which
    /// agents and skills the parent's lists show (until they choose, Team lists the first by name
    /// that can be listed). It follows
    /// the working folders as they change; the first one is created if it does not exist yet. The
    /// files as the tools reach them (reading anywhere in home, changing inside the working folders,
    /// with the approvals for changes elsewhere and the history every change goes into) are a
    /// workspace of this conversation's own: a folder the person refused is not asked about again
    /// within it, and is asked again in the next one.
    /// - record: the conversation to start the model's side of: from its history when it was used
    ///   before, and from its saved computation when it is the one shown at the last quit.
    static func startConversation(for record: ConversationRecord) async throws -> any AgentConversation {
        try FileManager.default.createDirectory(at: workingFolders.folders[0], withIntermediateDirectories: true)
        let workspace = FileWorkspace(home: .homeDirectory, folders: workingFolders, approver: approvals, changes: changes)
        let definitions = Definitions.load(from: [BuiltInDefinitions.folder, agents.folder])
        let listing = ListingStorage.load()
        let mcp = await servers.tools(for: definitions.servers, approver: approvals)
        loaded.withLock { $0 = (definitions, listing, mcp.tools) }
        started = definitions
        let team = Assistant.team(definitions, listing: listing, workspace: workspace, browser: browser, extra: mcp.tools)
        show(definitions, team: team, servers: mcp.servers, serverProblems: mcp.problems, differ: false)
        return try await Assistant.startConversation(
            host: host, team: team, workspace: workspace, browser: browser, history: record.history,
            saved: ConversationStorage.saved(for: record))
    }

    /// Reads the definition files again and shows them in the ライブラリ window, with the MCP servers
    /// as a conversation start would have them (a new one starts, a changed one starts again). The
    /// running conversation keeps the definitions it started with; the window says when they
    /// differ. A procedure started from now on is what the window shows (it runs beside the
    /// conversation, with children of its own).
    static func reloadDefinitions() async {
        let definitions = Definitions.load(from: [BuiltInDefinitions.folder, agents.folder])
        let listing = ListingStorage.load()
        let mcp = await servers.tools(for: definitions.servers, approver: approvals)
        loaded.withLock { $0 = (definitions, listing, mcp.tools) }
        let team = Assistant.teamForInspection(definitions, listing: listing, extra: mcp.tools)
        show(definitions, team: team, servers: mcp.servers, serverProblems: mcp.problems, differ: started != definitions)
    }

    /// What the ライブラリ window shows: the definitions as they fit the tools, who has what, the
    /// names a child can be given, and the files that could not be used.
    private static func show(
        _ definitions: Definitions, team: Team, servers: [MCPServerStatus], serverProblems: [DefinitionProblem], differ: Bool
    ) {
        agents.show(
            definitions, agents: team.children.map { AgentDirectory.Agent(definition: $0.definition, skills: $0.skills) },
            skills: team.skills.map { skill in
                AgentDirectory.Skill(
                    definition: skill, readers: team.children.filter { $0.skills.contains(skill) }.map(\.name),
                    readableByParent: team.parentSkills.contains(skill))
            },
            procedures: definitions.procedures,
            // Only the tools that fit (one whose program is missing is among the problems instead).
            tools: definitions.tools.filter { tool in !team.problems.contains { $0.file == tool.file } },
            servers: servers.map { AgentDirectory.Server(definition: $0.definition, tools: $0.tools, problem: $0.problem) },
            availableTools: team.toolNames, problems: team.problems + serverProblems, listing: team.listing,
            differsFromConversation: differ)
    }

    /// Before the app quits: stops the MCP servers, and writes the current conversation's
    /// computation for the next launch. Not for an empty conversation: it holds only the prelude,
    /// which every launch has anyway.
    static func saveForQuit() async {
        await servers.stopAll()
        guard let session = conversations.session, !conversations.current.isEmpty else { return }
        await ConversationStorage.saveComputation(of: session, id: conversations.current.id)
    }
}
