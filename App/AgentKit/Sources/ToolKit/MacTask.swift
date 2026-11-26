import Foundation

/// A task for another Mac with the files it names: what that Mac gets, one rule for both ways of
/// asking. The person's "@mac:…" names the files dropped into the composer (PeerAsking knows their
/// paths); the agent's ask_agent names files by their paths in the task (TaskFiles finds them). Each
/// path the task writes becomes the file's name, because the other Mac has folders of its own (the
/// files land in its `received/<short id>/` under their names), only where the path stands alone;
/// a path written in double quotes becomes the name in quotes. At most `limit` files go, the first ones the task names, each once;
/// the paths past that stay as they are written, and their files do not go.
public struct MacTask: Sendable, Equatable {
    /// The task as the other Mac gets it.
    public let text: String
    /// The files that go with it, in the order the task names them.
    public let files: [URL]
    /// The paths past the limit, as the task writes them.
    public let leftOver: [String]

    /// - paths: each path as the task writes it, with its file; one the task does not contain is
    ///   left out.
    public init(_ task: String, naming paths: [(written: String, file: URL)], limit: Int) {
        let named = paths.compactMap { path in Self.places(of: path.written, in: task).first.map { (path, at: $0.lowerBound) } }
            .sorted { $0.at < $1.at }.map(\.0)
        var files: [URL] = []
        var renamed: [(written: String, file: URL)] = []
        var leftOver: [String] = []
        for path in named {
            if !files.contains(path.file) {
                guard files.count < limit else {
                    leftOver.append(path.written)
                    continue
                }
                files.append(path.file)
            }
            renamed.append(path)
        }
        // Only where a path stands alone ("~/memo.txt", not the start of "~/memo.txt.old"), the
        // longest first, so a path inside a longer one does not cut that one up.
        var replacements: [(range: Range<String.Index>, name: String)] = []
        for path in renamed.sorted(by: { $0.written.count > $1.written.count }) {
            for range in Self.places(of: path.written, in: task) where !replacements.contains(where: { $0.range.overlaps(range) }) {
                replacements.append((range, Self.name(of: path.file, as: path.written)))
            }
        }
        var text = task
        for replacement in replacements.sorted(by: { $0.range.lowerBound > $1.range.lowerBound }) {
            text.replaceSubrange(replacement.range, with: replacement.name)
        }
        self.text = text
        self.files = files
        self.leftOver = leftOver
    }

    /// Where `written` stands alone in `task`: not run into more of a path on either side (letters,
    /// digits and . _ - / ~ of ASCII; Japanese around it is fine, "「~/a.txt」を"). A "." after it
    /// that ends the sentence ("… notes.txt.") is no more of the path.
    private static func places(of written: String, in task: String) -> [Range<String.Index>] {
        guard !written.isEmpty else { return [] }
        var found: [Range<String.Index>] = []
        var from = task.startIndex
        while let range = task.range(of: written, range: from..<task.endIndex) {
            from = range.upperBound
            let before = range.lowerBound > task.startIndex ? task[task.index(before: range.lowerBound)] : nil
            if !isPathCharacter(before), !continuesPath(task, at: range.upperBound) { found.append(range) }
        }
        return found
    }

    /// Whether more of a path follows at `index`: a path character, but not a "." that ends the
    /// sentence (one with no path character after it).
    private static func continuesPath(_ task: String, at index: String.Index) -> Bool {
        guard index < task.endIndex, isPathCharacter(task[index]) else { return false }
        guard task[index] == "." else { return true }
        let next = task.index(after: index)
        return isPathCharacter(next < task.endIndex ? task[next] : nil)
    }

    private static func isPathCharacter(_ character: Character?) -> Bool {
        guard let character, character.isASCII else { return false }
        return character.isLetter || character.isNumber || "._-/~".contains(character)
    }

    /// The file's name, in quotes when the path was written in them.
    private static func name(of file: URL, as written: String) -> String {
        let quoted = written.count > 1 && written.hasPrefix("\"") && written.hasSuffix("\"")
        return quoted ? "\"\(file.lastPathComponent)\"" : file.lastPathComponent
    }
}
