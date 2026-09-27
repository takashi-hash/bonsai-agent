/// The fields a tool's and an MCP server's definition files share: `command`, the program and its
/// arguments, and `confirm`, whether the person is asked before a run.
enum CommandSyntax {
    /// "command: /usr/bin/wc -lw {path}" → ["/usr/bin/wc", "-lw", "{path}"]: split at spaces; a
    /// word with spaces in it goes between double quotes ("~/Library/Application Support/x.py");
    /// never through a shell, so nothing else is special.
    static func command(_ matter: FrontMatter) throws -> [String] {
        var words: [String] = []
        var word = ""
        var inWord = false
        var quoted = false
        for character in try matter.text("command") {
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
        guard !words.isEmpty else { throw DefinitionError("command がありません") }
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
