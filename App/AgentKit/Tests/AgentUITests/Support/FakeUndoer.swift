import Foundation
import ToolKit

/// Says every call can be undone once, lists `files` as what each call left changed until it is
/// undone, and remembers what was undone.
actor FakeUndoer: ChangeUndoing, ChangeListing {
    private(set) var undone: [UUID] = []
    private let files: [URL]

    init(files: [URL] = []) {
        self.files = files
    }

    func canUndo(callID: UUID) -> Bool {
        !undone.contains(callID)
    }

    func undo(callID: UUID) {
        undone.append(callID)
    }

    func files(changedBy callID: UUID) -> [URL] {
        undone.contains(callID) ? [] : files
    }
}
