import Foundation

/// A skill as its file (`Skills/<name>/SKILL.md`) describes it: steps for one kind of task, read
/// into the conversation when needed. It brings no tools; `tools` are the ones its steps use, and
/// only an agent that has them all can use it.
public struct SkillDefinition: DefinitionFile, Equatable {
    public static let kind = DefinitionKind.skill
    public let name: String
    /// One line in the list: when to use this skill.
    public let description: String
    public let tools: [String]
    public let steps: String
    public let file: URL

    public init(name: String, description: String, tools: [String], steps: String, file: URL) {
        self.name = name
        self.description = description
        self.tools = tools
        self.steps = steps
        self.file = file
    }

    /// The tools its steps use that an agent with `tools` lacks: only an agent that lacks none can
    /// read it (Team leaves a child out that names such a skill; the form greys it out).
    public func toolsMissing(from tools: [String]) -> [String] {
        self.tools.filter { !tools.contains($0) }
    }

    /// The definition as its file is written (what `init(reading:file:)` reads).
    public var fileText: String {
        var lines = ["---", "name: \(name)", "description: \(description)"]
        if !tools.isEmpty { lines.append("tools: \(tools.joined(separator: ", "))") }
        lines += ["---", steps, ""]
        return lines.joined(separator: "\n")
    }

    /// Reads a file's text; throws a `DefinitionError` saying what to fix.
    public init(reading text: String, file: URL) throws {
        let matter = try FrontMatter(text)
        try matter.checkKeys(allowed: ["name", "description", "tools"])
        let name = try matter.name()
        let description = try matter.description()
        guard !matter.body.isEmpty else { throw DefinitionError("手順（下の --- より後）がありません") }
        try DefinitionLimits.check(matter.body, "手順", atMost: DefinitionLimits.stepsCharacters)
        self.init(name: name, description: description, tools: matter.list("tools"), steps: matter.body, file: file)
    }
}
