import Foundation

extension URL {
    /// The path as people read it, with the home folder as "~": "~/Library/Application Support/BonsaiAgent".
    var tildePath: String {
        (path as NSString).abbreviatingWithTildeInPath
    }
}
