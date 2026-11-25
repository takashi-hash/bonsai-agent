import Foundation

/// Lists the files one tool call left created or changed: what a request from the other Mac made,
/// for the card that asks the person which files go back with the reply. FileTools' change history
/// (FileChanges) implements it, beside ChangeUndoing.
public protocol ChangeListing: Sendable {
    /// The files the call created, edited or moved, where they are now, oldest first: not the ones
    /// it moved to the trash, not folders, and nothing of a change that was taken back.
    func files(changedBy callID: UUID) async -> [URL]
}
