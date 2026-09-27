import Foundation

/// The agents, skills, procedures, tools and MCP servers that were loaded, and the files that were
/// not (with the reason).
public struct Definitions: Sendable, Equatable {
    /// Sorted by name, so the parent's lists (and with them the saved start of its conversation)
    /// do not depend on the order the files were found in. Any number: which of them the parent's
    /// lists show is the Listing's business.
    public var agents: [AgentDefinition]
    public var skills: [SkillDefinition]
    /// Sorted by name too. The person starts one by "/name", so a procedure never shares a
    /// skill's name (see `load`).
    public var procedures: [ProcedureDefinition]
    /// Sorted by name. Command-line tools for child agents (`Tools/<name>.md`).
    public var tools: [ToolDefinition]
    /// Sorted by name. MCP servers whose tools child agents can have (`MCP/<name>.md`).
    public var servers: [ServerDefinition]
    public var problems: [DefinitionProblem]

    public init(
        agents: [AgentDefinition] = [], skills: [SkillDefinition] = [], procedures: [ProcedureDefinition] = [],
        tools: [ToolDefinition] = [], servers: [ServerDefinition] = [], problems: [DefinitionProblem] = []
    ) {
        self.agents = agents
        self.skills = skills
        self.procedures = procedures
        self.tools = tools
        self.servers = servers
        self.problems = problems
    }

    /// Where the app keeps the person's definitions (the app's own come from its bundle): the
    /// evals put a scenario's in the same place of a stand-in home.
    public static func defaultFolder(inHome home: URL) -> URL {
        home.appending(path: "Library/Application Support/BonsaiAgent")
    }

    /// Why a new definition may not have this name, or nil: a definition of the kind has it
    /// already, or a skill and a procedure would share it ("/name" could not tell them apart, so
    /// `load` leaves the procedure out).
    public func problem(naming name: String, as kind: DefinitionKind) -> String? {
        let taken: [String] =
            switch kind {
            case .agent: agents.map(\.name)
            case .skill: skills.map(\.name)
            case .procedure: procedures.map(\.name)
            case .tool: tools.map(\.name)
            case .server: servers.map(\.name)
            }
        if taken.contains(name) { return "同じ名前があります" }
        if kind == .skill, procedures.contains(where: { $0.name == name }) { return "定型処理「\(name)」と同じ名前です（/名前 で区別できません）" }
        if kind == .procedure, skills.contains(where: { $0.name == name }) { return "スキル「\(name)」と同じ名前です（/名前 で区別できません）" }
        return nil
    }

    /// Copies a definition file into `folder` at its place in the layout (`Agents/<name>.md`,
    /// `Skills/<name>/SKILL.md`, `Procedures/<name>.md`, …), so a built-in one can be changed there;
    /// an existing file is kept.
    /// Returns the file in `folder`.
    public static func copy(_ file: URL, into folder: URL) throws -> URL {
        let destination = DefinitionFolder.place(of: file, in: folder)
        if !FileManager.default.fileExists(atPath: destination.path) {
            try FileManager.default.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
            try FileManager.default.copyItem(at: file, to: destination)
        }
        return destination
    }

    /// Reads the folders in order (see DefinitionFolder). A definition replaces one with the same
    /// name from an earlier folder, so the app's own folder goes first and the person's last.
    /// A procedure named like a skill (from any folder) is left out: "/name" could not tell them
    /// apart. So is one whose 子に頼む names an agent no file defines.
    public static func load(from folders: [URL]) -> Definitions {
        var agents: [String: AgentDefinition] = [:]
        var skills: [String: SkillDefinition] = [:]
        var procedures: [String: ProcedureDefinition] = [:]
        var tools: [String: ToolDefinition] = [:]
        var servers: [String: ServerDefinition] = [:]
        var problems: [DefinitionProblem] = []
        for folder in folders {
            let found = DefinitionFolder.read(folder)
            problems += found.problems
            merge(found.agents, into: &agents, name: \.name, file: \.file, problems: &problems)
            merge(found.skills, into: &skills, name: \.name, file: \.file, problems: &problems)
            merge(found.procedures, into: &procedures, name: \.name, file: \.file, problems: &problems)
            merge(found.tools, into: &tools, name: \.name, file: \.file, problems: &problems)
            merge(found.servers, into: &servers, name: \.name, file: \.file, problems: &problems)
        }
        for procedure in procedures.values.sorted(by: { $0.name < $1.name }) {
            if skills[procedure.name] != nil {
                problems.append(DefinitionProblem(file: procedure.file, message: "スキル「\(procedure.name)」と同じ名前です（/名前 で区別できません）"))
                procedures[procedure.name] = nil
            } else if let name = procedure.steps.lazy.compactMap(Self.askedAgent).first(where: { agents[$0] == nil }) {
                problems.append(DefinitionProblem(file: procedure.file, message: "子に頼む: 「\(name)」というエージェントはいません（Agents/\(name).md がありません）"))
                procedures[procedure.name] = nil
            }
        }
        return Definitions(
            agents: agents.values.sorted { $0.name < $1.name }, skills: skills.values.sorted { $0.name < $1.name },
            procedures: procedures.values.sorted { $0.name < $1.name }, tools: tools.values.sorted { $0.name < $1.name },
            servers: servers.values.sorted { $0.name < $1.name }, problems: problems)
    }

    /// The child a 子に頼む step names.
    private static func askedAgent(_ step: ProcedureStep) -> String? {
        if case .askAgent(let name, _) = step { name } else { nil }
    }

    /// Two files of one folder with the same name: the first (by file name) is kept.
    private static func merge<T>(
        _ found: [T], into known: inout [String: T], name: KeyPath<T, String>, file: KeyPath<T, URL>,
        problems: inout [DefinitionProblem]
    ) {
        var seen: Set<String> = []
        for item in found {
            guard seen.insert(item[keyPath: name]).inserted else {
                problems.append(DefinitionProblem(file: item[keyPath: file], message: "name「\(item[keyPath: name])」がほかのファイルと同じです"))
                continue
            }
            known[item[keyPath: name]] = item
        }
    }
}
