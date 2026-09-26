import Foundation

/// The two parts of a definition file: the fields between the `---` lines at the top, and the text
/// after them.
///
///     ---
///     name: web
///     tools: search_web, open_page
///     ---
///     The text (instructions or steps).
///
/// A small subset of YAML on purpose: one `key: value` per line, lists separated by commas. The two
/// fields every definition has, `name` and `description`, are read and checked here.
struct FrontMatter {
    let fields: [String: String]
    let body: String

    init(_ text: String) throws {
        var lines = text.split(separator: "\n", omittingEmptySubsequences: false).map {
            $0.trimmingCharacters(in: .whitespaces)
        }
        guard lines.first == "---" else {
            throw DefinitionError("1 行目が「---」ではありません（先頭の --- と --- の間に name などを書きます）")
        }
        lines.removeFirst()
        guard let end = lines.firstIndex(of: "---") else {
            throw DefinitionError("項目の終わりの「---」がありません")
        }
        var fields: [String: String] = [:]
        for (index, line) in lines[..<end].enumerated() where !line.isEmpty && !line.hasPrefix("#") {
            let lineNumber = index + 2
            guard let colon = line.firstIndex(of: ":") else {
                throw DefinitionError("\(lineNumber) 行目は「項目: 値」の形にしてください")
            }
            let key = line[..<colon].trimmingCharacters(in: .whitespaces)
            guard fields[key] == nil else {
                throw DefinitionError("\(lineNumber) 行目: \(key) が 2 回あります")
            }
            fields[key] = Self.unquoted(line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces))
        }
        self.fields = fields
        self.body = lines[(end + 1)...].joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Fails on a key the file kind does not know, so a typo (`skill:`) is not silently ignored.
    func checkKeys(allowed: [String]) throws {
        if let unknown = fields.keys.sorted().first(where: { !allowed.contains($0) }) {
            throw DefinitionError("\(unknown) という項目はありません（使えるのは \(allowed.joined(separator: "・"))）")
        }
    }

    func text(_ key: String) throws -> String {
        guard let value = fields[key], !value.isEmpty else {
            throw DefinitionError("\(key) がありません")
        }
        return value
    }

    /// The name the definition is called by (see DefinitionLimits.checkName).
    func name() throws -> String {
        let name = try text("name")
        try DefinitionLimits.checkName(name)
        return name
    }

    /// One line of the parent's list, so it is kept short.
    func description() throws -> String {
        let description = try text("description")
        try DefinitionLimits.check(description, "説明（description）", atMost: DefinitionLimits.descriptionCharacters)
        return description
    }

    /// Empty when the key is missing.
    func list(_ key: String) -> [String] {
        (fields[key] ?? "").split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }

    private static func unquoted(_ value: String) -> String {
        for quote in ["\"", "'"] where value.count >= 2 && value.hasPrefix(quote) && value.hasSuffix(quote) {
            return String(value.dropFirst().dropLast())
        }
        return value
    }
}
