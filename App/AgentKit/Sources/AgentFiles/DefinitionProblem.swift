import Foundation

/// A definition that was not loaded, and why. Shown on screen so the person can fix the file.
public struct DefinitionProblem: Error, Sendable, Equatable, CustomStringConvertible {
    public let file: URL
    public let message: String

    public init(file: URL, message: String) {
        self.file = file
        self.message = message
    }

    /// Which kind of definition the file is, from its place in the layout.
    public var kind: DefinitionKind? {
        DefinitionKind.kindAndName(of: file)?.kind
    }

    /// "Agents/web.md: …", "weather/SKILL.md: …", "Procedures/monthly-report.md: …"
    public var description: String {
        "\(file.deletingLastPathComponent().lastPathComponent)/\(file.lastPathComponent): \(message)"
    }
}
