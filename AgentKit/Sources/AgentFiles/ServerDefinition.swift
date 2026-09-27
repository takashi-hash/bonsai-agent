import Foundation

/// An MCP server as its file (`MCP/<name>.md`) describes it: the command that starts it (it talks
/// JSON-RPC over its standard input and output), so its tools can be given to child agents by
/// name (`<server>-<tool>`) without Swift. Starting it and asking it for its tools is MCPTools'
/// business; the parent never has them.
///
///     ---
///     name: glossary
///     description: 社内の用語集を引くサーバー
///     command: /usr/bin/python3 ~/mcp/glossary.py
///     confirm: no
///     ---
public struct ServerDefinition: DefinitionFile, Equatable {
    public static let kind = DefinitionKind.server
    public let name: String
    /// One line for people: what the server offers.
    public let description: String
    /// The program and its arguments, as ToolDefinition.command.
    public let command: [String]
    /// Whether the person is asked (a card) before a tool of this server runs, unless the server
    /// marks the tool as read-only.
    public let confirms: Bool
    public let file: URL

    public init(name: String, description: String, command: [String], confirms: Bool, file: URL) {
        self.name = name
        self.description = description
        self.command = command
        self.confirms = confirms
        self.file = file
    }

    /// The definition as its file is written (what `init(reading:file:)` reads).
    public var fileText: String {
        var lines = ["---", "name: \(name)", "description: \(description)", "command: \(CommandSyntax.line(command))"]
        if !confirms { lines.append("confirm: no") }
        lines += ["---", ""]
        return lines.joined(separator: "\n")
    }

    /// Reads a file's text; throws a `DefinitionError` saying what to fix.
    init(reading text: String, file: URL) throws {
        let matter = try FrontMatter(text)
        try matter.checkKeys(allowed: ["name", "description", "command", "confirm"])
        self.init(
            name: try matter.name(), description: try matter.description(), command: try CommandSyntax.command(matter),
            confirms: try CommandSyntax.confirms(matter), file: file)
    }
}
