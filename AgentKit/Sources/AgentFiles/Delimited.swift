/// The pieces of a text between a pair of marks, in order: the "{key}" placeholders of a step or
/// a command, the 「…」 words of a 検査する step.
enum Delimited {
    static func items(in text: String, from open: Character, to close: Character) -> [String] {
        var items: [String] = []
        var rest = Substring(text)
        while let start = rest.firstIndex(of: open), let end = rest[start...].firstIndex(of: close) {
            items.append(String(rest[rest.index(after: start)..<end]))
            rest = rest[rest.index(after: end)...]
        }
        return items
    }

    /// The names between { and }.
    static func placeholders(in text: String) -> [String] {
        items(in: text, from: "{", to: "}")
    }
}
