import Foundation

/// A working-folder list kept in memory. For tests and evals; the app keeps its list on screen.
public actor InMemoryWorkingFolders: WorkingFolders {
    private var folders: [URL]

    public init(_ folders: [URL]) {
        self.folders = folders
    }

    public func current() -> [URL] {
        folders
    }

    public func add(_ folder: URL) {
        if !folders.contains(where: { $0.path == folder.path }) { folders.append(folder) }
    }

    /// Replaces the whole list, as the person can on screen.
    public func set(_ folders: [URL]) {
        self.folders = folders
    }
}
