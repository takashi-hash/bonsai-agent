import Foundation
import ToolKit

/// Says every call can be undone once, and remembers what was undone.
actor FakeUndoer: ChangeUndoing {
    private(set) var undone: [UUID] = []

    func canUndo(callID: UUID) -> Bool {
        !undone.contains(callID)
    }

    func undo(callID: UUID) {
        undone.append(callID)
    }
}
