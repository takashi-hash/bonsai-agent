import Foundation

/// A definition that was not loaded, and why. Shown on screen so the person can fix the file.
public struct DefinitionProblem: Error, Sendable, Equatable, CustomStringConvertible {
    public let file: URL
    public let message: String

    public init(file: URL, message: String) {
        self.file = file
        self.message = message
    }

    /// Whether the file is a skill's (`Skills/<name>/SKILL.md`).
    public var isAboutSkill: Bool {
        file.lastPathComponent == DefinitionFolder.skillFile
    }

    /// Whether the file is a procedure's (`Procedures/<name>.md`).
    public var isAboutProcedure: Bool {
        folder == DefinitionFolder.proceduresFolder
    }

    /// Whether the file is a tool's (`Tools/<name>.md`).
    public var isAboutTool: Bool {
        folder == DefinitionFolder.toolsFolder
    }

    /// Whether the file is an MCP server's (`MCP/<name>.md`).
    public var isAboutServer: Bool {
        folder == DefinitionFolder.serversFolder
    }

    /// Whether the file is an agent's (`Agents/<name>.md`): none of the other kinds.
    public var isAboutAgent: Bool {
        !isAboutSkill && !isAboutProcedure && !isAboutTool && !isAboutServer
    }

    private var folder: String {
        file.deletingLastPathComponent().lastPathComponent
    }

    /// "Agents/web.md: …", "weather/SKILL.md: …", "Procedures/monthly-report.md: …"
    public var description: String {
        "\(file.deletingLastPathComponent().lastPathComponent)/\(file.lastPathComponent): \(message)"
    }
}
