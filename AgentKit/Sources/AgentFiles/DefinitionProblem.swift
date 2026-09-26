import Foundation

/// A definition that was not loaded, and why. Shown on screen so the person can fix the file.
public struct DefinitionProblem: Error, Sendable, Equatable, CustomStringConvertible {
    public let file: URL
    public let message: String

    public init(file: URL, message: String) {
        self.file = file
        self.message = message
    }

    /// Whether the file is a skill's (otherwise an agent's or a procedure's).
    public var isAboutSkill: Bool {
        file.lastPathComponent == DefinitionFolder.skillFile
    }

    /// Whether the file is a procedure's (`Procedures/<name>.md`).
    public var isAboutProcedure: Bool {
        file.deletingLastPathComponent().lastPathComponent == DefinitionFolder.proceduresFolder
    }

    /// "Agents/web.md: …", "weather/SKILL.md: …", "Procedures/monthly-report.md: …"
    public var description: String {
        "\(file.deletingLastPathComponent().lastPathComponent)/\(file.lastPathComponent): \(message)"
    }
}
