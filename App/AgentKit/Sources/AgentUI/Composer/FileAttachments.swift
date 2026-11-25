public import Foundation

/// Files the person hands to the conversation (dropped on it, or pasted after being copied in the
/// Finder): their paths, in the form the model reads, added to the composer's text.
/// - name: how the model reads a file's path. The app gives the tools' own rule (relative inside
///   the main working folder, ~/… in the home folder), so the screen knows nothing of paths.
public struct FileAttachments: Sendable {
    let name: @MainActor @Sendable (URL) -> String

    public init(name: @escaping @MainActor @Sendable (URL) -> String) {
        self.name = name
    }

    /// The composer's text with the paths at its end, separated by spaces (one with a space in it
    /// in quotes) and followed by one, so the message can go on after them. Not lines: the field
    /// drops a newline at the end of its text.
    @MainActor func text(adding files: [URL], to input: String) -> String {
        var text = input
        if let last = text.last, !last.isWhitespace { text += " " }
        let paths = files.map(name).map { $0.contains(where: \.isWhitespace) ? "\"\($0)\"" : $0 }
        return text + paths.joined(separator: " ") + " "
    }
}
