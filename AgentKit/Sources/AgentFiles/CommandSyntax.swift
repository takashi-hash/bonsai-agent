/// The fields a tool's and an MCP server's definition files share: `command`, the program and its
/// arguments, and `confirm`, whether the person is asked before a run. The command line is words
/// split at spaces; a word with spaces in it goes between double quotes
/// ("~/Library/Application Support/x.py"); never through a shell, so nothing else is special.
public enum CommandSyntax {
    /// "/usr/bin/wc -lw {path}" → ["/usr/bin/wc", "-lw", "{path}"]. Throws on an unclosed quote.
    public static func words(in line: String) throws -> [String] {
        var words: [String] = []
        var word = ""
        var inWord = false
        var quoted = false
        for character in line {
            if character == "\"" {
                quoted.toggle()
                inWord = true
            } else if character.isWhitespace && !quoted {
                if inWord { words.append(word) }
                (word, inWord) = ("", false)
            } else {
                word.append(character)
                inWord = true
            }
        }
        guard !quoted else { throw DefinitionError("command の引用符「\"」が閉じていません") }
        if inWord { words.append(word) }
        return words
    }

    /// The words as a `command:` line, the inverse of `words`.
    public static func line(_ words: [String]) -> String {
        words.map { $0.contains(where: \.isWhitespace) ? "\"\($0)\"" : $0 }.joined(separator: " ")
    }

    static func command(_ matter: FrontMatter) throws -> [String] {
        let words = try words(in: try matter.textAsWritten("command"))
        guard !words.isEmpty else { throw DefinitionError("command がありません") }
        return words
    }

    /// "confirm: no" turns the card off; "yes" or no line keeps it. Anything else is a mistake.
    static func confirms(_ matter: FrontMatter) throws -> Bool {
        switch matter.fields["confirm"] {
        case nil, "yes": return true
        case "no": return false
        default: throw DefinitionError("confirm は yes か no です")
        }
    }
}
