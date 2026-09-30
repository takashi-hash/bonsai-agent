import AgentFiles
import Foundation
import Observation

/// The child agents, skills, procedures, command-line tools and MCP servers the conversation has
/// (with their definitions, so the ライブラリ window can show what they do), which agents and
/// skills the parent's lists show (the person marks them here; a mark counts from the next
/// conversation), and the definition files that could not be used. Filled at every conversation
/// start by whoever loads the definitions (the app), and again when the person asks (`reload`) or
/// makes a definition in the window (`create`), which writes its file into the person's folder.
/// Hands what the person chose in the ライブラリ window on to the chat: an address to type, or a
/// procedure to run.
@MainActor
@Observable
public final class AgentDirectory {
    public struct Agent: Identifiable, Equatable, Sendable {
        public let definition: AgentDefinition
        /// The skills it may read.
        public let skills: [SkillDefinition]
        public var id: String { definition.name }
        public var name: String { definition.name }

        public init(definition: AgentDefinition, skills: [SkillDefinition]) {
            self.definition = definition
            self.skills = skills
        }
    }

    public struct Skill: Identifiable, Equatable, Sendable {
        public let definition: SkillDefinition
        /// The child agents that may read it (they have all its tools), by name.
        public let readers: [String]
        /// Whether the parent may read it (it has all its tools).
        public let readableByParent: Bool
        public var id: String { definition.name }
        public var name: String { definition.name }

        public init(definition: SkillDefinition, readers: [String], readableByParent: Bool) {
            self.definition = definition
            self.readers = readers
            self.readableByParent = readableByParent
        }
    }

    /// An MCP server from an `MCP/<name>.md` file, and the tools it offered when it was started.
    public struct Server: Identifiable, Equatable, Sendable {
        public let definition: ServerDefinition
        /// The tools the server returned, by the name a child's `tools` gives them (`<server>-<tool>`).
        public let tools: [String]
        /// Why it could not be started or asked for its tools, when it could not.
        public let problem: String?
        public var id: String { definition.name }
        public var name: String { definition.name }

        public init(definition: ServerDefinition, tools: [String], problem: String? = nil) {
            self.definition = definition
            self.tools = tools
            self.problem = problem
        }
    }

    /// A completion the composer offers after "@" (an agent) or "/" (a skill or a procedure).
    struct Suggestion: Identifiable, Equatable, Sendable {
        /// "@web", "/weather"
        let text: String
        let description: String
        var id: String { text }
    }

    /// The definitions as loaded (every file that read), for the names a new one may not take.
    public private(set) var definitions = Definitions()
    public private(set) var agents: [Agent] = []
    public private(set) var skills: [Skill] = []
    /// The procedures the person can start; the model never does, so no listing applies to them.
    public private(set) var procedures: [ProcedureDefinition] = []
    /// The command-line tools (`Tools/<name>.md`) child agents can have; the model never picks one
    /// from a list. Which agents have one is derived (`users(ofTool:)`).
    public private(set) var tools: [ToolDefinition] = []
    /// The MCP servers whose tools child agents can have.
    public private(set) var servers: [Server] = []
    /// The names a child agent can be given in its `tools`: the parent's own tools, the commands
    /// of the definition files and the MCP servers' tools.
    public private(set) var availableTools: [String] = []
    /// The definition files that could not be used, with the reason.
    public private(set) var problems: [DefinitionProblem] = []
    /// Which agents and skills the parent's lists show (the 常時 ones).
    public private(set) var listing = Listing()
    /// Whether what is shown differs from the definitions the conversation started with (a file
    /// was made or changed since, and read again): those count from the next conversation.
    public private(set) var differsFromConversation = false
    /// An address ("@web", "/weather") the person chose in the ライブラリ window, for the chat's
    /// composer to take (ChatView watches it).
    private(set) var pendingAddress: String?
    /// A procedure the person chose to run in the ライブラリ window, with its inputs, for the chat
    /// to take and run (ChatView watches it).
    private(set) var pendingProcedure: ProcedureRequest?
    /// Where the person's definition files go (Agents/, Skills/, Procedures/, Tools/, MCP/).
    public let folder: URL
    private let onListingChange: @MainActor (Listing) -> Void
    private let onReload: @MainActor () async -> Void

    /// - onListingChange: called with the new listing after the person marked or unmarked one (the app saves it).
    /// - onReload: reads the definition files again and calls `show` (the app, as at a conversation start).
    public init(
        folder: URL, onListingChange: @escaping @MainActor (Listing) -> Void = { _ in },
        onReload: @escaping @MainActor () async -> Void
    ) {
        self.folder = folder
        self.onListingChange = onListingChange
        self.onReload = onReload
    }

    public func show(
        _ definitions: Definitions, agents: [Agent], skills: [Skill], procedures: [ProcedureDefinition], tools: [ToolDefinition],
        servers: [Server], availableTools: [String], problems: [DefinitionProblem], listing: Listing, differsFromConversation: Bool
    ) {
        self.definitions = definitions
        self.agents = agents
        self.skills = skills
        self.procedures = procedures
        self.tools = tools
        self.servers = servers
        self.availableTools = availableTools
        self.problems = problems
        self.listing = listing
        self.differsFromConversation = differsFromConversation
    }

    /// Reads the definition files again and shows the result here.
    func reload() async {
        await onReload()
    }

    /// Writes a new definition's file into the person's folder (never over one) and reads the
    /// definitions again, so it shows here at once and counts from the next conversation. First
    /// the definition is checked the way its file will be read, and its name against the loaded
    /// ones; what is wrong is thrown as words for the person (CreationProblem, or the writer's).
    func create(_ definition: some DefinitionFile) async throws {
        if let problem = DefinitionCheck.problem(in: definition) { throw CreationProblem(problem) }
        if let taken = definitions.problem(naming: definition.name, as: type(of: definition).kind) { throw CreationProblem(taken) }
        _ = try DefinitionWriter.write(definition, into: folder)
        await reload()
    }

    /// Copies a definition that came with the app into the person's folder at its place (an
    /// existing file is kept) and reads the definitions again, so the window shows the copy, which
    /// replaces the app's own, at once. Returns the copy.
    func copyBuiltIn(_ file: URL) async throws -> URL {
        let copy = try Definitions.copy(file, into: folder)
        await reload()
        return copy
    }

    var listedAgents: [Agent] { agents.filter { listing.agents.contains($0.name) } }
    var otherAgents: [Agent] { agents.filter { !listing.agents.contains($0.name) } }
    var listedSkills: [Skill] { skills.filter { isListed($0) } }
    var otherSkills: [Skill] { skills.filter { !isListed($0) } }

    func isListed(_ agent: Agent) -> Bool { listing.agents.contains(agent.name) }
    /// A skill only children can read is never in the parent's list, whatever is marked: it takes
    /// no place there and does not count toward the limit.
    func isListed(_ skill: Skill) -> Bool { skill.readableByParent && listing.skills.contains(skill.name) }

    /// Whether one more can be marked for the parent's list (the limits are DefinitionLimits').
    var hasRoomForAgents: Bool { listedAgents.count < DefinitionLimits.listedAgents }
    var hasRoomForSkills: Bool { listedSkills.count < DefinitionLimits.listedSkills }

    /// Marks or unmarks an agent for the parent's list; one more only while the list has room.
    func setListed(_ agent: Agent, _ listed: Bool) {
        guard !listed || hasRoomForAgents else { return }
        if listed { listing.agents.insert(agent.name) } else { listing.agents.remove(agent.name) }
        onListingChange(listing)
    }

    /// Marks or unmarks a skill the parent can read; one more only while the list has room.
    func setListed(_ skill: Skill, _ listed: Bool) {
        guard !listed || (skill.readableByParent && hasRoomForSkills) else { return }
        if listed { listing.skills.insert(skill.name) } else { listing.skills.remove(skill.name) }
        onListingChange(listing)
    }

    /// The agents whose name or description contains `text` (any case); all of them for an empty text.
    func agents(matching text: String) -> [Agent] {
        agents.filter { Self.matches(text, $0.name, $0.definition.description) }
    }

    func skills(matching text: String) -> [Skill] {
        skills.filter { Self.matches(text, $0.name, $0.definition.description) }
    }

    func procedures(matching text: String) -> [ProcedureDefinition] {
        procedures.filter { Self.matches(text, $0.name, $0.description) }
    }

    func tools(matching text: String) -> [ToolDefinition] {
        tools.filter { Self.matches(text, $0.name, $0.description) }
    }

    func servers(matching text: String) -> [Server] {
        servers.filter { Self.matches(text, $0.name, $0.definition.description) }
    }

    /// The item of the definition named so, when there is one of that kind: where a name written
    /// in another definition (an agent's skills, a procedure's child) leads, and nowhere while
    /// that one is gone or never loaded.
    func item(for name: String, kind: DefinitionKind) -> LibraryItem? {
        names(of: kind).contains(name) ? LibraryItem(kind: kind, name: name) : nil
    }

    /// Where a tool named in a child's (or a skill's) `tools` is shown in the ライブラリ window: the
    /// `Tools/` file of that name, or the MCP server that offered it; nil for the parent's own
    /// tools (read_file …), which have no page.
    func item(forTool name: String) -> LibraryItem? {
        if let tool = item(for: name, kind: .tool) { return tool }
        if let server = servers.first(where: { $0.tools.contains(name) }) { return LibraryItem(kind: .server, name: server.name) }
        return nil
    }

    /// The child agents whose `tools` name this tool (a `Tools/` file's, an MCP server's, or the
    /// parent's own), by name; empty while none does.
    func users(ofTool name: String) -> [String] {
        users(ofTools: [name])
    }

    /// The child agents whose `tools` name any of these (an MCP server's tools), by name, each once.
    func users(ofTools names: [String]) -> [String] {
        agents.filter { agent in agent.definition.tools.contains(where: names.contains) }.map(\.name)
    }

    private func names(of kind: DefinitionKind) -> [String] {
        switch kind {
        case .agent: agents.map(\.name)
        case .skill: skills.map(\.name)
        case .procedure: procedures.map(\.name)
        case .tool: tools.map(\.name)
        case .server: servers.map(\.name)
        }
    }

    func requestAddress(_ address: String) {
        pendingAddress = address
    }

    func takeAddress() -> String? {
        defer { pendingAddress = nil }
        return pendingAddress
    }

    /// - inputs: the values the person gave; a missing one takes the definition's default.
    func requestProcedure(_ definition: ProcedureDefinition, inputs: [String: String]) {
        pendingProcedure = ProcedureRequest(definition: definition, inputs: inputs)
    }

    func takeProcedureRequest() -> ProcedureRequest? {
        defer { pendingProcedure = nil }
        return pendingProcedure
    }

    /// Whether a definition came with the app rather than from the person's folder.
    func isBuiltIn(_ file: URL) -> Bool {
        !file.path.hasPrefix(folder.path)
    }

    /// The completions to offer while the person is typing a name after "@" (an agent) or "/" (a
    /// skill the parent can read, then a procedure) at the start of the input. "/name" does
    /// nothing for a skill only children can read (it is reached through "@child"), so none is offered.
    func suggestions(for input: String) -> [Suggestion] {
        guard let mark = input.first, mark == "@" || mark == "/", !input.contains(where: \.isWhitespace) else { return [] }
        let typed = input.dropFirst()
        if mark == "@" {
            return agents.filter { $0.name.hasPrefix(typed) }.map { Suggestion(text: "@\($0.name)", description: $0.definition.description) }
        }
        return skills.filter { $0.readableByParent && $0.name.hasPrefix(typed) }
            .map { Suggestion(text: "/\($0.name)", description: $0.definition.description) }
            + procedures.filter { $0.name.hasPrefix(typed) }.map { Suggestion(text: "/\($0.name)", description: $0.description) }
    }

    private static func matches(_ text: String, _ name: String, _ description: String) -> Bool {
        text.isEmpty || name.localizedCaseInsensitiveContains(text) || description.localizedCaseInsensitiveContains(text)
    }
}
