public import Foundation
public import Observation
public import ToolKit

/// The working folders as shown on screen: the folders the agent may change without asking. The
/// person adds and removes them here; a tool adds one after the person allowed it on a card. The
/// first folder is the main one, where relative paths start, and there is always at least one.
@MainActor
@Observable
public final class WorkingFolderList: WorkingFolders {
    public private(set) var folders: [URL]
    private let onChange: @MainActor ([URL]) -> Void

    /// - onChange: called with the new list after every change (the app saves it).
    public init(_ folders: [URL], onChange: @escaping @MainActor ([URL]) -> Void = { _ in }) {
        precondition(!folders.isEmpty, "作業フォルダが1つもありません")
        self.folders = folders
        self.onChange = onChange
    }

    public func current() -> [URL] {
        folders
    }

    public func add(_ folder: URL) {
        let folder = folder.standardizedFileURL
        guard !folders.contains(where: { $0.path == folder.path }) else { return }
        folders.append(folder)
        onChange(folders)
    }

    /// Moves the folder to the front: relative paths then start there.
    public func makeMain(_ folder: URL) {
        guard let index = folders.firstIndex(where: { $0.path == folder.path }), index > 0 else { return }
        folders.insert(folders.remove(at: index), at: 0)
        onChange(folders)
    }

    /// Does nothing for the last folder: the agent always needs a main folder.
    public func remove(_ folder: URL) {
        guard folders.count > 1, folders.contains(where: { $0.path == folder.path }) else { return }
        folders.removeAll { $0.path == folder.path }
        onChange(folders)
    }
}
