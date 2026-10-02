/// Puts the model's values into a command from a definition file: every `{name}` in a word becomes
/// that parameter's value, wherever and however often it stands (`--out={name}.txt`). A value stays
/// one word however many spaces it holds; nothing goes through a shell.
public enum CommandTemplate {
    public static func fill(_ command: [String], with values: [String: String]) -> [String] {
        command.map { fill($0, with: values) }
    }

    /// A `{name}` without a value stays as it is.
    static func fill(_ word: String, with values: [String: String]) -> String {
        var filled = ""
        var rest = Substring(word)
        while let open = rest.firstIndex(of: "{"), let close = rest[open...].firstIndex(of: "}") {
            let name = String(rest[rest.index(after: open)..<close])
            filled += rest[..<open]
            filled += values[name] ?? String(rest[open...close])
            rest = rest[rest.index(after: close)...]
        }
        return filled + rest
    }
}
