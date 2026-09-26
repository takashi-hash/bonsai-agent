import Foundation

/// A skill as its file (`Skills/<name>/SKILL.md`) describes it: steps for one kind of task, read
/// into the conversation when needed. It brings no tools; `tools` are the ones its steps use, and
/// only an agent that has them all can use it.
public struct SkillDefinition: Sendable, Equatable {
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

    /// Reads a file's text; throws a `DefinitionError` saying what to fix.
    init(reading text: String, file: URL) throws {
        let matter = try FrontMatter(text)
        try matter.checkKeys(allowed: ["name", "description", "tools"])
        let name = try matter.name()
        let description = try matter.description()
        guard !matter.body.isEmpty else { throw DefinitionError("手順（下の --- より後）がありません") }
        try DefinitionLimits.check(matter.body, "手順", atMost: DefinitionLimits.stepsCharacters)
        self.init(name: name, description: description, tools: matter.list("tools"), steps: matter.body, file: file)
    }
}
