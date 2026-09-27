import Foundation

/// The kinds of definition file, and where a file of each kind goes inside a definitions folder:
///
///     Agents/<name>.md
///     Skills/<name>/SKILL.md
///     Procedures/<name>.md
///     Tools/<name>.md
///     MCP/<name>.md
public enum DefinitionKind: String, CaseIterable, Sendable, Identifiable {
    case agent
    case skill
    case procedure
    case tool
    case server

    public var id: Self { self }

    /// The folder inside a definitions folder.
    public var folder: String {
        switch self {
        case .agent: "Agents"
        case .skill: "Skills"
        case .procedure: "Procedures"
        case .tool: "Tools"
        case .server: "MCP"
        }
    }

    /// Only a skill's file has a folder of its own, told by its fixed name.
    private static let skillFile = "SKILL.md"

    /// The folder of this kind's files inside `root`.
    public func folder(in root: URL) -> URL {
        root.appending(path: folder)
    }

    /// The file for a definition named `name`, from the definitions folder: "Agents/web.md",
    /// "Skills/weather/SKILL.md".
    public func relativePath(named name: String) -> String {
        switch self {
        case .skill: "\(folder)/\(name)/\(Self.skillFile)"
        default: "\(folder)/\(name).md"
        }
    }

    public func file(named name: String, in root: URL) -> URL {
        root.appending(path: relativePath(named: name))
    }

    /// The kind and name a definition file's place says it has (from any definitions folder), or
    /// nil for a file that is not at a place of the layout.
    public static func kindAndName(of file: URL) -> (kind: DefinitionKind, name: String)? {
        let parts = file.pathComponents
        guard parts.count >= 2 else { return nil }
        if file.lastPathComponent == skillFile, parts.count >= 3, parts[parts.count - 3] == DefinitionKind.skill.folder {
            return (.skill, parts[parts.count - 2])
        }
        guard file.pathExtension == "md", let kind = allCases.first(where: { $0 != .skill && $0.folder == parts[parts.count - 2] }) else {
            return nil
        }
        return (kind, file.deletingPathExtension().lastPathComponent)
    }
}
