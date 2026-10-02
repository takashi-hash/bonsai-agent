import Foundation

/// The folders where tools may change things without asking. The person keeps the list (on screen
/// in the app). When a tool has to change something elsewhere, it asks the person (`Approver`) whether
/// that folder may become a working folder too, and adds it here, so each folder is asked about once.
public protocol WorkingFolders: Sendable {
    /// The folders now. The person may add or remove folders while a conversation runs.
    func current() async -> [URL]
    func add(_ folder: URL) async
}
