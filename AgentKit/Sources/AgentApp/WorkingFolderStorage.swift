import Foundation

/// Keeps the person's working folders between launches (in the app's preferences).
enum WorkingFolderStorage {
    static let key = "workingFolders"

    /// The saved folders, or the default one the first time.
    static func load() -> [URL] {
        let saved = (UserDefaults.standard.stringArray(forKey: key) ?? []).map { URL(fileURLWithPath: $0) }
        return saved.isEmpty ? [defaultFolder] : saved
    }

    static func save(_ folders: [URL]) {
        UserDefaults.standard.set(folders.map(\.path), forKey: key)
    }

    /// `$BONSAI_WORKSPACE` when set, otherwise ~/Documents/BonsaiAgent.
    static var defaultFolder: URL {
        if let path = ProcessInfo.processInfo.environment["BONSAI_WORKSPACE"], !path.isEmpty {
            return URL(fileURLWithPath: (path as NSString).expandingTildeInPath)
        }
        return URL.homeDirectory.appending(path: "Documents/BonsaiAgent")
    }
}
