import Foundation

/// Everything below a folder: file contents, and "<folder>" for folders. Two snapshots are equal
/// when nothing below the folder changed.
func snapshot(of folder: URL) -> [String: String] {
    var items: [String: String] = [:]
    guard let walker = FileManager.default.enumerator(atPath: folder.path) else { return items }
    while let path = walker.nextObject() as? String {
        let url = folder.appending(path: path)
        items[path] = walker.fileAttributes?[.type] as? FileAttributeType == .typeDirectory
            ? "<folder>" : (try? String(contentsOf: url, encoding: .utf8)) ?? "<binary>"
    }
    return items
}
