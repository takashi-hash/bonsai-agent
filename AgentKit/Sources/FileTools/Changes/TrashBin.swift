import Foundation

/// Where deleted files and folders go. Deleting only moves things here, so it can be taken back.
public enum TrashBin: Sendable {
    /// The Mac's Trash (the app).
    case system
    /// A plain folder (tests and evals, so they never touch the real Trash).
    case folder(URL)

    /// Moves the item to the trash and returns where it is now.
    func discard(_ url: URL) throws -> URL {
        switch self {
        case .system:
            var result: NSURL?
            try FileManager.default.trashItem(at: url, resultingItemURL: &result)
            guard let result else { throw CocoaError(.fileNoSuchFile) }
            return result as URL
        case .folder(let folder):
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let destination = Self.freeName(for: url.lastPathComponent, in: folder)
            try FileManager.default.moveItem(at: url, to: destination)
            return destination
        }
    }

    /// "a.txt", then "a 2.txt", "a 3.txt"… like Finder does.
    static func freeName(for name: String, in folder: URL) -> URL {
        let base = (name as NSString).deletingPathExtension
        let ext = (name as NSString).pathExtension
        var candidate = folder.appending(path: name)
        var number = 2
        while candidate.exists {
            candidate = folder.appending(path: ext.isEmpty ? "\(base) \(number)" : "\(base) \(number).\(ext)")
            number += 1
        }
        return candidate
    }
}
