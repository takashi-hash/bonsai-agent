import Foundation

/// One change a file tool made, with what is needed to take it back (see `FileChanges`).
public enum Change: Codable, Sendable, Equatable {
    /// A new file or folder.
    case created(URL)
    /// A file's content changed; `before` is a copy of the file as it was.
    case edited(URL, before: URL)
    case moved(from: URL, to: URL)
    /// Moved to the trash; `inTrash` is where it is now.
    case trashed(URL, inTrash: URL)
}
