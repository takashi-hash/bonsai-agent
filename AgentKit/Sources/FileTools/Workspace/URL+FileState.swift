import Foundation

/// What is on disk at a URL, read without following symlinks where it matters.
extension URL {
    var exists: Bool {
        FileManager.default.fileExists(atPath: path)
    }

    var isDirectory: Bool {
        (try? resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true
    }

    /// True for the link itself, whether or not its target exists.
    var isSymbolicLink: Bool {
        (try? FileManager.default.attributesOfItem(atPath: path))?[.type] as? FileAttributeType == .typeSymbolicLink
    }

    var fileSize: Int {
        (try? resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0
    }

    /// The closest folder above this path that exists (a new file's folders may not exist yet).
    var nearestExistingFolder: URL {
        var folder = deletingLastPathComponent()
        while !folder.exists, folder.path != "/" {
            folder = folder.deletingLastPathComponent()
        }
        return folder
    }
}
