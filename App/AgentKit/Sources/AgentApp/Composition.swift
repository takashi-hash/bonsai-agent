import AgentCore
import AgentFiles
import AgentUI
import Agents
import FileTools
import Foundation
import MCPTools
import PeerLink
import Synchronization
import WebTools

/// The one place that decides what the app is made of: which agents, which folders, who approves,
/// where the history of changes goes, which browser, what runs the procedures.
@MainActor
enum Composition {
    /// Model settings (model folder, thinking, sampling). See AgentConfig. Every message carries
    /// today's date (the model does not know it).
    static let host = ModelHost(config: AgentConfig(modelDirectory: ModelFolderStorage.folder, preludeFolder: LibraryFolder.prelude, today: { Date() }))

    /// The screen that puts the model in place when its folder does not hold it (download, copy from
    /// another Mac, choose a folder); the chosen folder is remembered and the model loaded from it.
    static let modelSetup = ModelSetup(pack: .bonsai25, models: ModelFolderStorage.models, folder: ModelFolderStorage.folder) {
        chosen in await useModel(chosen)
    }

    private static func useModel(_ chosen: URL?) async {
        ModelFolderStorage.save(chosen)
        await host.useModel(at: ModelFolderStorage.folder)
    }

    /// Where the agent may change things without asking. The person edits the list at the top of the
    /// window; it is saved between launches.
    static let workingFolders = WorkingFolderList(WorkingFolderStorage.load(), onChange: WorkingFolderStorage.save)

    /// Changing something outside the working folders, and sending a web form, wait here until the
    /// person answers on screen, unless the person chose in the settings' 「確認」 tab to have them
    /// approved without asking (ApprovalMode, read at each card, so a change counts at once).
    static let approvals = ApprovalCenter {
        UserDefaults.standard.string(forKey: ApprovalMode.key).flatMap(ApprovalMode.init(rawValue:)) ?? .askEachTime
    }

    /// The agent's web browser, inside the app (none of Safari's logins). The window shows its page.
    static let browser = WebBrowser(approver: approvals)

    /// Every change the agent makes, so the person can take it back while the app runs: copies of
    /// edited files are kept in the library's History (the ones earlier runs left are removed first:
    /// they can no longer be put back), deleted things go to the Trash.
    static let changes: FileChanges = {
        FileChanges.removeEarlierCopies(in: historyFolder)
        return FileChanges(backups: historyFolder, trash: .system)
    }()

    /// Where the copies of edited files go.
    static let historyFolder = LibraryFolder.url.appending(path: "History")

    /// "アプリのデータを消す…" (docs/uninstall.md): every place the app keeps something, and the
    /// system's ways of removing the browser's data, the network cache and the settings.
    static let eraser: AppDataEraser = {
        let bundleID = Bundle.main.bundleIdentifier ?? "local.BonsaiAgent"
        let system = URL.libraryDirectory
        return AppDataEraser(
            places: .init(
                library: LibraryFolder.url, modelFolder: { ModelFolderStorage.folder }, models: ModelFolderStorage.models, pack: .bonsai25,
                conversations: ConversationStorage.folder, history: historyFolder, prelude: LibraryFolder.prelude,
                siteData: system.appending(path: "WebKit/\(bundleID)"), networkCache: system.appending(path: "Caches/\(bundleID)"),
                settings: system.appending(path: "Preferences/\(bundleID).plist")),
            system: .init(
                removeSiteData: { await WebBrowser.removeSiteData() },
                removeNetworkCache: { URLCache.shared.removeAllCachedResponses() },
                removeSettings: { UserDefaults.standard.removePersistentDomain(forName: bundleID) },
                trash: { try FileManager.default.trashItem(at: $0, resultingItemURL: nil) }, keys: peerKeys))
    }()

    /// This copy's keys for other Macs, in the login keychain under a name of this library's own.
    static let peerKeys = KeychainKeyStore(service: LibraryFolder.keychainService)

    /// The person's other Macs (Settings > ほかの Mac): this Mac's identity, the Macs it paired with,
    /// and listening for them while the person has it on. Pairing shows the computer's name unless
    /// the person gives another.
    static let peers = PeerService(keys: peerKeys, defaultName: Host.current().localizedName ?? "Mac")

    /// At launch: listens for the other Macs when the person left that on, answers the requests of
    /// the paired ones, and delivers this Mac's own (both pick up what the sessions of the last run
    /// left).
    static func startPeers() {
        let client = requestClient
        peers.peersReady = { client.dialNow() }
        peers.start()
        let server = requestServer
        Task {
            for await session in peers.sessions { server.serve(session.channel, from: session.peer) }
        }
        client.start()
    }

    /// The requests the person ("@mac:<name> …") and the agent (ask_agent) send the paired Macs,
    /// kept in the conversations they were asked from, and their delivery: one connection to each
    /// paired Mac with requests waiting for it, dialed with this Mac's identity; the files that come
    /// back go into the main working folder's `received/`. The requests of removed conversations
    /// that may still be answered are kept in the preferences until acked (ForgottenSessionStorage).
    static let requestClient = RequestClient(
        conversations: conversations, forgotten: ForgottenSessions(ForgottenSessionStorage.load(), onChange: ForgottenSessionStorage.save),
        shown: { shownPath($0) }, dialer: peers.makeDialer(), mainFolder: mainFolder)

    /// The chat's way to ask the paired Macs: the composer's handles, and the messages it takes
    /// instead of the model.
    static let asking = PeerAsking(requests: requestClient.requests) { peers.peersToAsk }

    /// The agent's way to ask the paired Macs (ask_agent lists them after the children): the same
    /// requests and cards, marked as the agent's. Only the chat's conversations get it.
    static let agentAsking = AgentAsking(requests: requestClient.requests) { peers.peersToAsk }

    /// The main working folder for the files from other Macs (`received/`), made if missing; one
    /// that cannot be made fails as a file is written into it.
    private static func mainFolder() -> URL {
        (try? makeMainFolder()) ?? workingFolders.folders[0]
    }

    /// The main working folder, made if missing.
    @discardableResult
    private static func makeMainFolder() throws -> URL {
        let folder = workingFolders.folders[0]
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    /// Runs the paired Macs' requests, each in a request conversation of its own beside the chat:
    /// the parent assistant made as for a new conversation (startRequestConversation), on the same
    /// model queue, folders, approvals and history of changes. Received files go into the main
    /// working folder's `received/`. An answer goes back at once for the Macs the person chose so in
    /// Settings (PeerService).
    static let requestServer = RequestServer(
        conversations: conversations, runner: RequestRunner(queue: host.queue) { try await startRequestConversation() },
        changes: changes, approvals: approvals, mainFolder: mainFolder, returnsWithoutConfirmation: { peers.returnsWithoutConfirmation })

    /// The conversations, shown in the sidebar; the chat moves between them. Saved as they change
    /// (ConversationStorage), the one shown last opening again at launch.
    static let conversations = ConversationList(
        records: ConversationStorage.load(), currentID: ConversationStorage.lastID, onChange: ConversationStorage.apply)

    /// Files dropped on the conversation or pasted into the composer are named the way the tools
    /// name paths for the model.
    static let attachments = FileAttachments { shownPath($0) }

    /// How the tools name a path for the model (PathNames): relative inside the main working folder,
    /// ~/… in home. The screen, which knows nothing of paths, is given it.
    private static func shownPath(_ file: URL) -> String {
        PathNames(home: .homeDirectory, main: workingFolders.folders[0]).shown(file)
    }

    /// A conversation past this many tokens is summed up by the model and started over from the
    /// summary (Compaction, AssistantCompactor). The default comes from the measurements in
    /// docs/conversations.md; the settings window sets another one (`defaults write … compactAt N`
    /// too, for trying one out). Read at each answer, so a change counts at once.
    static let compaction = Compaction(
        limit: { UserDefaults.standard.object(forKey: Compaction.limitKey) as? Int ?? Compaction.defaultLimit }, compactor: AssistantCompactor())

    /// The person's own agents, skills and procedures: the library's Agents/<name>.md,
    /// Skills/<name>/SKILL.md and Procedures/<name>.md (a file here replaces the app's own one with
    /// the same name), and which agents and skills the parent's lists show; that choice is saved
    /// between launches.
    static let agents = AgentDirectory(folder: LibraryFolder.url, onListingChange: ListingStorage.save) { await reloadDefinitions() }

    /// What the person chose in the ライブラリ window for the chat window to take: an address to
    /// type, a procedure to run.
    static let requests = ChatRequests()

    /// The MCP servers of the definition files (MCP/<name>.md): started at a conversation start,
    /// kept running between conversations, and asked again at every start for the tools the
    /// children that name them get. Stopped when the app quits (saveForQuit).
    static let servers = MCPServerRegistry()

    /// What was read last, at a conversation start or when the person asked in the ライブラリ window
    /// (the definitions with the MCP servers' tools, and the person's marks for the parent's lists,
    /// nil until they mark any): what the window shows. The runner takes the procedure to run and
    /// the children it may ask from here, so 実行 runs what the person is looking at.
    nonisolated private static let loaded = Mutex<(source: TeamSource, listing: Listing?)>((TeamSource(), nil))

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
            procedures: { loaded.withLock { $0.source.definitions.procedures } },
            team: { workspace in
                let (source, listing) = loaded.withLock { $0 }
                return source.team(listing: listing, workspace: workspace, browser: pages)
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
    /// within it, and is asked again in the next one. ask_agent lists the paired Macs that can be
    /// asked as it starts (a change in the pairings shows from the next start).
    /// - record: the conversation to start the model's side of: from its history when it was used
    ///   before, and from its saved computation when it is the one shown at the last quit.
    static func startConversation(for record: ConversationRecord) async throws -> any AgentConversation {
        let workspace = try newWorkspace()
        let source = await TeamSource.read(personsFolder: agents.folder, servers: servers, approver: approvals)
        let listing = ListingStorage.load()
        loaded.withLock { $0 = (source, listing) }
        started = source.definitions
        let team = source.team(listing: listing, workspace: workspace, browser: browser)
        show(source, team: team, differ: false)
        return try await Assistant.startConversation(
            host: host, team: team, workspace: workspace, browser: browser, history: record.history,
            saved: ConversationStorage.saved(for: record), macs: agentAsking)
    }

    /// The conversation a request from another Mac runs in: the parent as `startConversation` makes
    /// one (the definition files read again, a workspace of its own), from an empty history, with no
    /// Mac to ask (requests do not chain). The ライブラリ window keeps showing the chat's
    /// conversation's definitions.
    static func startRequestConversation() async throws -> any AgentConversation {
        let workspace = try newWorkspace()
        let source = await TeamSource.read(personsFolder: agents.folder, servers: servers, approver: approvals)
        let team = source.team(listing: ListingStorage.load(), workspace: workspace, browser: browser)
        return try await Assistant.startRequestConversation(host: host, team: team, workspace: workspace, browser: browser)
    }

    /// A workspace of a conversation's own (see startConversation), the main folder made first.
    private static func newWorkspace() throws -> FileWorkspace {
        try makeMainFolder()
        return FileWorkspace(home: .homeDirectory, folders: workingFolders, approver: approvals, changes: changes)
    }

    /// Reads the definition files again and shows them in the ライブラリ window, with the MCP servers
    /// as a conversation start would have them (a new one starts, a changed one starts again). The
    /// running conversation keeps the definitions it started with; the window says when they
    /// differ. A procedure started from now on is what the window shows (it runs beside the
    /// conversation, with children of its own).
    static func reloadDefinitions() async {
        let source = await TeamSource.read(personsFolder: agents.folder, servers: servers, approver: approvals)
        let listing = ListingStorage.load()
        loaded.withLock { $0 = (source, listing) }
        show(source, team: source.teamForInspection(listing: listing), differ: started != source.definitions)
    }

    /// What the ライブラリ window shows: the definitions as they fit the tools, who has what, the
    /// names a child can be given, and the files that could not be used.
    private static func show(_ source: TeamSource, team: Team, differ: Bool) {
        let definitions = source.definitions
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
            servers: source.servers.map { AgentDirectory.Server(definition: $0.definition, tools: $0.tools, problem: $0.problem) },
            availableTools: team.toolNames, problems: team.problems + source.serverProblems, listing: team.listing,
            differsFromConversation: differ)
    }

    /// Before the app quits: stops the MCP servers, and writes the current conversation's
    /// computation for the next launch. Not for an empty conversation: it holds only the prelude,
    /// which every launch has anyway.
    static func saveForQuit() async {
        await servers.stopAll()
        // After "アプリのデータを消す" nothing is written back.
        guard !eraser.hasErased, let session = conversations.session, !conversations.current.isEmpty else { return }
        await ConversationStorage.saveComputation(of: session, id: conversations.current.id)
    }
}
