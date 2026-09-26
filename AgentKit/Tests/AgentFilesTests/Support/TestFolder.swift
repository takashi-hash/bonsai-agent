import Foundation

/// A throwaway definitions folder (Agents/…, Skills/…/SKILL.md, Procedures/…) for one test.
struct TestFolder {
    let root = FileManager.default.temporaryDirectory.appending(path: "definitions-test-\(UUID().uuidString)")

    func write(_ path: String, _ text: String) throws {
        let url = root.appending(path: path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: url, atomically: true, encoding: .utf8)
    }

    /// An agent file with the given parts.
    static func agent(_ name: String, description: String = "テスト用", tools: String = "read_file", body: String = "指示") -> String {
        "---\nname: \(name)\ndescription: \(description)\ntools: \(tools)\n---\n\(body)\n"
    }

    /// A procedure file with the given parts; the default body has the steps in a valid order.
    static func procedure(
        _ name: String, description: String = "テスト用", body: String = "1. 集める: notes/*.md\n2. まとめる: 一覧に\n3. 書き出す: 結果.txt"
    ) -> String {
        "---\nname: \(name)\ndescription: \(description)\n---\n\(body)\n"
    }
}
