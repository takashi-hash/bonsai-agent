import Foundation

/// A child agent as its file (`Agents/<name>.md`) describes it: its name, when to ask it, the tools
/// and skills it may use, and its instructions. Whether those tools and skills exist is checked
/// where the tools are known (Agents' Team).
public struct AgentDefinition: DefinitionFile, Equatable {
    public static let kind = DefinitionKind.agent
    public let name: String
    /// One line in the parent's list: when to ask this agent.
    public let description: String
    public let tools: [String]
    public let skills: [String]
    public let instructions: String
    public let file: URL

    public init(name: String, description: String, tools: [String], skills: [String], instructions: String, file: URL) {
        self.name = name
        self.description = description
        self.tools = tools
        self.skills = skills
        self.instructions = instructions
        self.file = file
    }

    /// The definition as its file is written (what `init(reading:file:)` reads).
    public var fileText: String {
        var lines = ["---", "name: \(name)", "description: \(description)", "tools: \(tools.joined(separator: ", "))"]
        if !skills.isEmpty { lines.append("skills: \(skills.joined(separator: ", "))") }
        lines += ["---", instructions, ""]
        return lines.joined(separator: "\n")
    }

    /// Reads a file's text; throws a `DefinitionError` saying what to fix.
    public init(reading text: String, file: URL) throws {
        let matter = try FrontMatter(text)
        try matter.checkKeys(allowed: ["name", "description", "tools", "skills"])
        let name = try matter.name()
        let description = try matter.description()
        let tools = matter.list("tools")
        guard !tools.isEmpty else { throw DefinitionError("tools がありません") }
        guard !matter.body.isEmpty else { throw DefinitionError("指示文（下の --- より後）がありません") }
        try DefinitionLimits.check(matter.body, "指示文", atMost: DefinitionLimits.instructionsCharacters)
        self.init(
            name: name, description: description, tools: tools, skills: matter.list("skills"),
            instructions: matter.body, file: file)
    }
}
