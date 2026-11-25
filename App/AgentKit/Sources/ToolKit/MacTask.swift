import Foundation

/// A task for another Mac with the files it names: what that Mac gets, one rule for both ways of
/// asking. The person's "@mac:…" names the files dropped into the composer (PeerAsking knows their
/// paths); the agent's ask_agent names files by their paths in the task (TaskFiles finds them). Each
/// path the task writes becomes the file's name, because the other Mac has folders of its own (the
/// files land in its `received/<short id>/` under their names); a path written in double quotes
/// becomes the name in quotes. At most `limit` files go, the first ones the task names, each once;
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
        let named = paths.compactMap { path in task.range(of: path.written).map { (path, at: $0.lowerBound) } }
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
        var text = task
        // The longest first, so a path inside a longer one does not cut that one up.
        for path in renamed.sorted(by: { $0.written.count > $1.written.count }) {
            text = text.replacingOccurrences(of: path.written, with: Self.name(of: path.file, as: path.written))
        }
        self.text = text
        self.files = files
        self.leftOver = leftOver
    }

    /// The file's name, in quotes when the path was written in them.
    private static func name(of file: URL, as written: String) -> String {
        let quoted = written.count > 1 && written.hasPrefix("\"") && written.hasSuffix("\"")
        return quoted ? "\"\(file.lastPathComponent)\"" : file.lastPathComponent
    }
}
