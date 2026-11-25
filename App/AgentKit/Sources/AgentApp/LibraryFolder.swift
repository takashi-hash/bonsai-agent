import AgentCore
import AgentFiles
import Foundation

/// Where the app keeps its own files: the history of changes, the conversations and the person's
/// definition files.
/// `$BONSAI_LIBRARY` when set (a separate copy of the app can then have its own), otherwise
/// ~/Library/Application Support/BonsaiAgent.
enum LibraryFolder {
    static var url: URL {
        chosen ?? Definitions.defaultFolder(inHome: .homeDirectory)
    }

    /// Where the computed starts of conversations are kept: the system's caches, or inside the
    /// library of a copy that has its own (so erasing a copy's data leaves the app's alone).
    static var prelude: URL {
        chosen.map { $0.appending(path: "Caches/Prelude", directoryHint: .isDirectory) } ?? AgentConfig.standardPreludeFolder
    }

    /// The keychain service of this copy's keys for other Macs (its identity and the Macs it paired
    /// with).
    static var keychainService: String { keychainService(for: url) }

    /// Named after the library folder, so that a copy with its own (BONSAI_LIBRARY) has its own
    /// identity: two copies sharing one would each take the other for itself. "Bonsai Agent" comes
    /// first, which is what the uninstall help tells the person to look for in Keychain Access.
    static func keychainService(for library: URL) -> String {
        "Bonsai Agent ほかの Mac（\(library.standardizedFileURL.path)）"
    }

    /// `$BONSAI_LIBRARY`, or nil when not set.
    private static var chosen: URL? {
        guard let path = ProcessInfo.processInfo.environment["BONSAI_LIBRARY"], !path.isEmpty else { return nil }
        return URL(fileURLWithPath: (path as NSString).expandingTildeInPath)
    }
}
