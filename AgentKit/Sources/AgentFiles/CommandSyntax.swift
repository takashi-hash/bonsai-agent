/// The fields a tool's and an MCP server's definition files share: `command`, the program and its
/// arguments, and `confirm`, whether the person is asked before a run.
enum CommandSyntax {
    /// "command: /usr/bin/wc -lw {path}" → ["/usr/bin/wc", "-lw", "{path}"]: split at spaces, no
    /// quoting (an argument with spaces comes through a parameter), never through a shell.
    static func command(_ matter: FrontMatter) throws -> [String] {
        let words = try matter.text("command").split(whereSeparator: \.isWhitespace).map(String.init)
        guard let program = words.first, !program.isEmpty else { throw DefinitionError("command がありません") }
        return words
    }

    /// "confirm: no" turns the card off; anything else (or no line) keeps it.
    static func confirms(_ matter: FrontMatter) throws -> Bool {
        switch matter.fields["confirm"] {
        case nil, "yes": return true
        case "no": return false
        default: throw DefinitionError("confirm は yes か no です")
        }
    }
}
