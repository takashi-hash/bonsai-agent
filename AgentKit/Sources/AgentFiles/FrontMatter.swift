import Foundation

/// The two parts of a definition file: the fields between the `---` lines at the top, and the text
/// after them.
///
///     ---
///     name: web
///     tools: search_web, open_page
///     inputs:
///       folder: reports
///     ---
///     The text (instructions or steps).
///
/// A small subset of YAML on purpose: one `key: value` per line, lists separated by commas, and one
/// level of indented `key: value` lines under a key whose own value is empty (a map; which keys
/// take one is the file kind's to say, see `checkKeys`). The two fields every definition has,
/// `name` and `description`, are read and checked here.
struct FrontMatter {
    let fields: [String: String]
    let body: String
    /// The top-level values before a pair of quotes around the whole value was taken off.
    private let written: [String: String]
    private let maps: [String: [(key: String, value: String)]]

    init(_ text: String) throws {
        let rawLines = text.split(separator: "\n", omittingEmptySubsequences: false)
        var lines = rawLines.map { $0.trimmingCharacters(in: .whitespaces) }
        guard lines.first == "---" else {
            throw DefinitionError("1 行目が「---」ではありません（先頭の --- と --- の間に name などを書きます）")
        }
        lines.removeFirst()
        guard let end = lines.firstIndex(of: "---") else {
            throw DefinitionError("項目の終わりの「---」がありません")
        }
        var fields: [String: String] = [:]
        var written: [String: String] = [:]
        var maps: [String: [(key: String, value: String)]] = [:]
        // The key whose indented lines are being read: the last one with an empty value.
        var open: String?
        for (index, line) in lines[..<end].enumerated() where !line.isEmpty && !line.hasPrefix("#") {
            let lineNumber = index + 2
            guard let colon = line.firstIndex(of: ":") else {
                throw DefinitionError("\(lineNumber) 行目は「項目: 値」の形にしてください")
            }
            let key = line[..<colon].trimmingCharacters(in: .whitespaces)
            let asWritten = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
            let value = Self.unquoted(asWritten)
            // The raw line still has its indentation (rawLines[0] is the first `---`).
            if rawLines[index + 1].first?.isWhitespace == true {
                guard let parent = open else {
                    throw DefinitionError("\(lineNumber) 行目: 字下げした「項目: 値」は、値を空にした項目（inputs: など）の下に書きます")
                }
                guard !maps[parent, default: []].contains(where: { $0.key == key }) else {
                    throw DefinitionError("\(lineNumber) 行目: \(key) が 2 回あります")
                }
                maps[parent, default: []].append((key, value))
            } else {
                guard fields[key] == nil else {
                    throw DefinitionError("\(lineNumber) 行目: \(key) が 2 回あります")
                }
                fields[key] = value
                written[key] = asWritten
                open = value.isEmpty ? key : nil
            }
        }
        self.fields = fields
        self.written = written
        self.maps = maps
        self.body = lines[(end + 1)...].joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Fails on a key the file kind does not know, so a typo (`skill:`) is not silently ignored; on
    /// indented lines under a key not in `maps` (the keys that take a map), so they are not silently
    /// dropped; and on a value written on a map key's own line (`inputs: x`).
    func checkKeys(allowed: [String], maps: [String] = []) throws {
        if let unknown = fields.keys.sorted().first(where: { !allowed.contains($0) }) {
            throw DefinitionError("\(unknown) という項目はありません（使えるのは \(allowed.joined(separator: "・"))）")
        }
        if let key = self.maps.keys.sorted().first(where: { !maps.contains($0) }) {
            let hint = maps.isEmpty ? "" : "（字下げして書けるのは \(maps.joined(separator: "・")) の下だけです）"
            throw DefinitionError("\(key) の下の字下げした行は使えません\(hint)")
        }
        if let key = maps.first(where: { !(fields[$0] ?? "").isEmpty }) {
            throw DefinitionError("\(key) は値を書かず、下に字下げして「項目: 値」を並べます")
        }
    }

    func text(_ key: String) throws -> String {
        guard let value = fields[key], !value.isEmpty else {
            throw DefinitionError("\(key) がありません")
        }
        return value
    }

    /// The value as it was written, its quotes kept: for a line whose quotes mean something (a
    /// command's quotes group its words), where `text` would take a pair around the whole line off.
    func textAsWritten(_ key: String) throws -> String {
        guard let value = written[key], !value.isEmpty else {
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

    /// The indented `key: value` lines under the key, in file order; empty when there are none.
    func map(_ key: String) -> [(key: String, value: String)] {
        maps[key] ?? []
    }

    private static func unquoted(_ value: String) -> String {
        for quote in ["\"", "'"] where value.count >= 2 && value.hasPrefix(quote) && value.hasSuffix(quote) {
            return String(value.dropFirst().dropLast())
        }
        return value
    }
}
