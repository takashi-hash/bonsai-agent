import Foundation

/// Takes back what one tool call changed. The chat offers 元に戻す on a tool call's row while
/// `canUndo` is true. FileTools' change history (FileChanges) implements it.
public protocol ChangeUndoing: Sendable {
    func canUndo(callID: UUID) async -> Bool
    /// Throws, with a reason for the person, when something is in the way.
    func undo(callID: UUID) async throws
}
