import Foundation
import ToolKit

/// Lists everything in the working folders for the search tools. Only the working folders: the whole
/// home folder would be hundreds of thousands of files. Walking the folders (instead of asking
/// Spotlight) finds new files at once and does not depend on what Spotlight has indexed, so evals
/// are repeatable.
enum WorkspaceWalker {
    static let limit = 2_000

    /// Files and folders in the working folders, in walking order, hidden ones skipped.
    static func items(in folders: [URL]) -> [URL] {
        // A working folder inside another one is walked as part of the outer one.
        let outermost = folders.filter { folder in
            !folders.contains { other in other != folder && folder.isWithin(other) }
        }
        var urls: [URL] = []
        for root in outermost {
            let walker = FileManager.default.enumerator(
                at: root, includingPropertiesForKeys: [.isDirectoryKey, .fileSizeKey],
                options: [.skipsHiddenFiles, .skipsPackageDescendants])
            while let url = walker?.nextObject() as? URL, urls.count < limit {
                urls.append(url)
            }
        }
        return urls
    }
}
