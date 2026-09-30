import AgentFiles
import Foundation

/// Where the app keeps its own files: the history of changes, the conversations and the person's
/// definition files.
/// `$BONSAI_LIBRARY` when set (a separate copy of the app can then have its own), otherwise
/// ~/Library/Application Support/BonsaiAgent.
enum LibraryFolder {
    static var url: URL {
        if let path = ProcessInfo.processInfo.environment["BONSAI_LIBRARY"], !path.isEmpty {
            return URL(fileURLWithPath: (path as NSString).expandingTildeInPath)
        }
        return Definitions.defaultFolder(inHome: .homeDirectory)
    }
}
