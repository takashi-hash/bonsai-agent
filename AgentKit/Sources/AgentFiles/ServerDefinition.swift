import Foundation

/// An MCP server as its file (`MCP/<name>.md`) describes it: the command that starts it (it talks
/// JSON-RPC over its standard input and output) and the environment variables it is started with
/// (its keys and settings, kept out of the command line), so its tools can be given to child
/// agents by name (`<server>-<tool>`) without Swift. Starting it and asking it for its tools is
/// MCPTools' business; the parent never has them.
///
///     ---
///     name: glossary
///     description: 社内の用語集を引くサーバー
///     command: /usr/bin/python3 ~/mcp/glossary.py
///     confirm: no
///     env:
///       GLOSSARY_FILE: ~/mcp/terms.csv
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
    /// Variables added to the app's environment for the server's process (`env:`), by name.
    public let environment: [String: String]
    public let file: URL

    public init(name: String, description: String, command: [String], confirms: Bool, environment: [String: String] = [:], file: URL) {
        self.name = name
        self.description = description
        self.command = command
        self.confirms = confirms
        self.environment = environment
        self.file = file
    }

    /// The definition as its file is written (what `init(reading:file:)` reads); variables in name order.
    public var fileText: String {
        var lines = ["---", "name: \(name)", "description: \(description)", "command: \(CommandSyntax.line(command))"]
        if !confirms { lines.append("confirm: no") }
        if !environment.isEmpty {
            lines.append("env:")
            lines += environment.keys.sorted().map { "  \($0): \(environment[$0] ?? "")" }
        }
        lines += ["---", ""]
        return lines.joined(separator: "\n")
    }

    /// Reads a file's text; throws a `DefinitionError` saying what to fix.
    init(reading text: String, file: URL) throws {
        let matter = try FrontMatter(text)
        try matter.checkKeys(allowed: ["name", "description", "command", "confirm", "env"], maps: ["env"])
        var environment: [String: String] = [:]
        for (key, value) in matter.map("env") {
            try Self.checkVariableName(key)
            environment[key] = value
        }
        self.init(
            name: try matter.name(), description: try matter.description(), command: try CommandSyntax.command(matter),
            confirms: try CommandSyntax.confirms(matter), environment: environment, file: file)
    }

    /// A variable's name as a shell accepts it: ASCII letters, digits and `_`, not starting with a digit.
    static func checkVariableName(_ name: String) throws {
        let allowed = name.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_") }
        guard allowed, let first = name.first, !first.isNumber else {
            throw DefinitionError("env の名前「\(name)」は英字・数字・_ で、数字から始めないでください")
        }
    }
}
