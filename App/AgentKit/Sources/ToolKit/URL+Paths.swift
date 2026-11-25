import Foundation

/// Where a URL is, by its path alone (nothing is read from disk).
extension URL {
    /// True for the folder itself and everything below it.
    public func isWithin(_ folder: URL) -> Bool {
        path == folder.path || path.hasPrefix(folder.path + "/")
    }
}
