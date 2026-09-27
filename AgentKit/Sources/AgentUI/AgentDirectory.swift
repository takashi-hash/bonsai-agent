import AgentFiles
import Foundation
import Observation

/// The child agents, skills, procedures, command-line tools and MCP servers the conversation has
/// (with their definitions, so the ライブラリ window can show what they do), which agents and
/// skills the parent's lists show (the person marks them here; a mark counts from the next
/// conversation), and the definition files that could not be used. Filled at every conversation
/// start by whoever loads the definitions (the app). Hands what the person chose in the ライブラリ
/// window on to the chat: an address to type, or a procedure to run.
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
        /// Who may read it: "アシスタント" and the agents by "@name".
        public let readers: [String]
        public var id: String { definition.name }
        public var name: String { definition.name }

        public init(definition: SkillDefinition, readers: [String]) {
            self.definition = definition
            self.readers = readers
        }
    }

    /// A command-line tool from a `Tools/<name>.md` file, and which child agents have it.
    public struct Tool: Identifiable, Equatable, Sendable {
        public let definition: ToolDefinition
        /// The agents whose `tools` name it, as "@name"; empty while none does.
        public let users: [String]
        public var id: String { definition.name }
        public var name: String { definition.name }

        public init(definition: ToolDefinition, users: [String]) {
            self.definition = definition
            self.users = users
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

    public private(set) var agents: [Agent] = []
    public private(set) var skills: [Skill] = []
    /// The procedures the person can start; the model never does, so no listing applies to them.
    public private(set) var procedures: [ProcedureDefinition] = []
    /// The command-line tools child agents can have; the model never picks one from a list.
    public private(set) var tools: [Tool] = []
    /// The MCP servers whose tools child agents can have.
    public private(set) var servers: [Server] = []
    /// The definition files that could not be used, with the reason.
    public private(set) var problems: [DefinitionProblem] = []
    /// Which agents and skills the parent's lists show (the 常時 ones).
    public private(set) var listing = Listing()
    /// An address ("@web", "/weather") the person chose in the ライブラリ window, for the chat's
    /// composer to take (ChatView watches it).
    private(set) var pendingAddress: String?
    /// A procedure the person chose to run in the ライブラリ window, with its inputs, for the chat
    /// to take and run (ChatView watches it).
    private(set) var pendingProcedure: ProcedureRequest?
    /// Where the person's definition files go (Agents/, Skills/, Procedures/, Tools/, MCP/).
    public let folder: URL
    private let onListingChange: @MainActor (Listing) -> Void

    /// - onListingChange: called with the new listing after the person marked or unmarked one (the app saves it).
    public init(folder: URL, onListingChange: @escaping @MainActor (Listing) -> Void = { _ in }) {
        self.folder = folder
        self.onListingChange = onListingChange
    }

    public func show(
        agents: [Agent], skills: [Skill], procedures: [ProcedureDefinition], tools: [Tool] = [], servers: [Server] = [],
        problems: [DefinitionProblem], listing: Listing
    ) {
        self.agents = agents
        self.skills = skills
        self.procedures = procedures
        self.tools = tools
        self.servers = servers
        self.problems = problems
        self.listing = listing
    }

    var listedAgents: [Agent] { agents.filter { listing.agents.contains($0.name) } }
    var otherAgents: [Agent] { agents.filter { !listing.agents.contains($0.name) } }
    var listedSkills: [Skill] { skills.filter { listing.skills.contains($0.name) } }
    var otherSkills: [Skill] { skills.filter { !listing.skills.contains($0.name) } }

    func isListed(_ agent: Agent) -> Bool { listing.agents.contains(agent.name) }
    func isListed(_ skill: Skill) -> Bool { listing.skills.contains(skill.name) }

    /// Marks or unmarks an agent for the parent's list; one more only while the list has room.
    func setListed(_ agent: Agent, _ listed: Bool) {
        guard !listed || listedAgents.count < DefinitionLimits.listedAgents else { return }
        if listed { listing.agents.insert(agent.name) } else { listing.agents.remove(agent.name) }
        onListingChange(listing)
    }

    func setListed(_ skill: Skill, _ listed: Bool) {
        guard !listed || listedSkills.count < DefinitionLimits.listedSkills else { return }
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

    func tools(matching text: String) -> [Tool] {
        tools.filter { Self.matches(text, $0.name, $0.definition.description) }
    }

    func servers(matching text: String) -> [Server] {
        servers.filter { Self.matches(text, $0.name, $0.definition.description) }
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
    /// skill, then a procedure) at the start of the input.
    func suggestions(for input: String) -> [Suggestion] {
        guard let mark = input.first, mark == "@" || mark == "/", !input.contains(where: \.isWhitespace) else { return [] }
        let typed = input.dropFirst()
        if mark == "@" {
            return agents.filter { $0.name.hasPrefix(typed) }.map { Suggestion(text: "@\($0.name)", description: $0.definition.description) }
        }
        return skills.filter { $0.name.hasPrefix(typed) }.map { Suggestion(text: "/\($0.name)", description: $0.definition.description) }
            + procedures.filter { $0.name.hasPrefix(typed) }.map { Suggestion(text: "/\($0.name)", description: $0.description) }
    }

    private static func matches(_ text: String, _ name: String, _ description: String) -> Bool {
        text.isEmpty || name.localizedCaseInsensitiveContains(text) || description.localizedCaseInsensitiveContains(text)
    }
}
