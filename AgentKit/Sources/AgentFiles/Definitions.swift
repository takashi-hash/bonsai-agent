import Foundation

/// The agents and skills that were loaded, and the files that were not (with the reason).
public struct Definitions: Sendable, Equatable {
    /// Sorted by name, so the parent's lists (and with them the saved start of its conversation)
    /// do not depend on the order the files were found in. Any number: which of them the parent's
    /// lists show is the Listing's business.
    public var agents: [AgentDefinition]
    public var skills: [SkillDefinition]
    public var problems: [DefinitionProblem]

    public init(agents: [AgentDefinition] = [], skills: [SkillDefinition] = [], problems: [DefinitionProblem] = []) {
        self.agents = agents
        self.skills = skills
        self.problems = problems
    }

    /// The folder of agent files inside a definitions folder (`Agents/<name>.md`).
    public static func agentsFolder(in folder: URL) -> URL { folder.appending(path: DefinitionFolder.agentsFolder) }
    /// The folder of skill folders inside a definitions folder (`Skills/<name>/SKILL.md`).
    public static func skillsFolder(in folder: URL) -> URL { folder.appending(path: DefinitionFolder.skillsFolder) }

    /// Copies a definition file into `folder` at its place in the layout (`Agents/<name>.md`,
    /// `Skills/<name>/SKILL.md`), so a built-in one can be changed there; an existing file is kept.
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
    public static func load(from folders: [URL]) -> Definitions {
        var agents: [String: AgentDefinition] = [:]
        var skills: [String: SkillDefinition] = [:]
        var problems: [DefinitionProblem] = []
        for folder in folders {
            let found = DefinitionFolder.read(folder)
            problems += found.problems
            merge(found.agents, into: &agents, name: \.name, file: \.file, problems: &problems)
            merge(found.skills, into: &skills, name: \.name, file: \.file, problems: &problems)
        }
        return Definitions(
            agents: agents.values.sorted { $0.name < $1.name }, skills: skills.values.sorted { $0.name < $1.name },
            problems: problems)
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
