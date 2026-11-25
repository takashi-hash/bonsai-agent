import Foundation
import ToolKit

/// Makes every change the file tools make, and keeps what is needed to take each one back:
///   created (file or folder)  → undo moves it to the trash
///   edited                    → a copy is kept before the change; undo puts it back
///   moved                     → undo moves it back
///   trashed                   → undo takes it out of the trash
/// Changes are grouped by the tool call that made them (`ToolCallContext`): the chat's 元に戻す
/// button takes back one call, and a request from the other Mac lists the files of its call to send
/// back. Does not decide what may be changed; `FileWorkspace` asks `FileAccess` first.
public actor FileChanges: ChangeUndoing, ChangeListing {
    struct Record: Sendable {
        let change: Change
        let callID: UUID?
        var undone = false
    }

    /// Where the copies of edited files go.
    let backups: URL
    let trash: TrashBin
    private var records: [Record] = []

    public init(backups: URL, trash: TrashBin) {
        self.backups = backups
        self.trash = trash
    }

    /// Everything changed so far, oldest first.
    public var all: [Change] { records.map(\.change) }

    /// Removes the copies of edited files that earlier runs left in `folder`. What was changed is
    /// remembered only while the app runs, so after a restart those copies can no longer be put
    /// back; they would only pile up, holding whatever the files held. Removes only the names
    /// `copyName` gives, so nothing else in the folder is touched. Call it before the
    /// run's first change.
    public static func removeEarlierCopies(in folder: URL) {
        guard let names = try? FileManager.default.contentsOfDirectory(atPath: folder.path) else { return }
        for name in names where isCopyName(name) {
            try? FileManager.default.removeItem(at: folder.appending(path: name))
        }
    }

    /// A copy is named "<UUID>-<the file's name>": unique, and still telling what it was.
    static func copyName(of name: String) -> String {
        "\(UUID().uuidString)-\(name)"
    }

    /// Whether `name` is one `copyName` gave.
    static func isCopyName(_ name: String) -> Bool {
        let uuidLength = 36
        return name.count > uuidLength + 1 && UUID(uuidString: String(name.prefix(uuidLength))) != nil
            && name.dropFirst(uuidLength).first == "-"
    }

    func createFile(_ url: URL, write: @Sendable (URL) async throws -> Void) async throws {
        try makeFolders(above: url)
        try await write(url)
        record(.created(url))
    }

    func editFile(_ url: URL, write: @Sendable (URL) async throws -> Void) async throws {
        let before = try keepCopy(of: url)
        try await write(url)
        record(.edited(url, before: before))
    }

    func move(_ source: URL, to destination: URL) throws {
        try makeFolders(above: destination)
        try FileManager.default.moveItem(at: source, to: destination)
        record(.moved(from: source, to: destination))
    }

    func makeFolder(_ url: URL) throws {
        try makeFolders(above: url)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false)
        record(.created(url))
    }

    func moveToTrash(_ url: URL) throws {
        record(.trashed(url, inTrash: try trash.discard(url)))
    }

    public func canUndo(callID: UUID) -> Bool {
        records.contains { $0.callID == callID && !$0.undone }
    }

    /// Each path the call created, edited or moved something to, once, that is a file now. A file
    /// it trashed later (or moved on) is no longer at that path, so it drops out with the folders.
    public func files(changedBy callID: UUID) -> [URL] {
        var files: [URL] = []
        for record in records where record.callID == callID && !record.undone {
            switch record.change {
            case .created(let url), .edited(let url, _), .moved(_, let url):
                if !files.contains(url) { files.append(url) }
            case .trashed:
                break
            }
        }
        return files.filter { $0.exists && !$0.isDirectory }
    }

    /// Takes back the call's changes, newest first. Stops at a change that cannot be taken back
    /// without losing something (for example when a new file is in the way).
    public func undo(callID: UUID) throws {
        for index in records.indices.reversed() where records[index].callID == callID && !records[index].undone {
            try revert(records[index].change)
            records[index].undone = true
        }
    }

    private func revert(_ change: Change) throws {
        switch change {
        case .created(let url):
            if url.exists { _ = try trash.discard(url) }
        case .edited(let url, let before):
            if url.exists { _ = try keepCopy(of: url) }
            try Data(contentsOf: before).write(to: url, options: .atomic)
        case .moved(let source, let destination):
            try moveBack(destination, to: source)
        case .trashed(let url, let inTrash):
            try moveBack(inTrash, to: url)
        }
    }

    private func moveBack(_ current: URL, to original: URL) throws {
        guard current.exists else { throw FileToolError.notFound(Self.shown(current)) }
        guard !original.exists else {
            throw FileToolError.alreadyExists(Self.shown(original), hint: "上書きになるので元に戻していません")
        }
        try FileManager.default.createDirectory(at: original.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.moveItem(at: current, to: original)
    }

    /// Creates the missing folders above `url`, recording the topmost new one so undo removes them too.
    private func makeFolders(above url: URL) throws {
        let parent = url.deletingLastPathComponent()
        guard !parent.exists else { return }
        var topmost = parent
        while !topmost.deletingLastPathComponent().exists { topmost = topmost.deletingLastPathComponent() }
        try FileManager.default.createDirectory(at: parent, withIntermediateDirectories: true)
        record(.created(topmost))
    }

    /// Copies the file into the backups folder, so its content can always be recovered.
    private func keepCopy(of url: URL) throws -> URL {
        try FileManager.default.createDirectory(at: backups, withIntermediateDirectories: true)
        let copy = backups.appending(path: Self.copyName(of: url.lastPathComponent))
        try FileManager.default.copyItem(at: url, to: copy)
        return copy
    }

    private func record(_ change: Change) {
        records.append(Record(change: change, callID: ToolCallContext.callID))
    }

    /// Undo errors are read by the person, not the model: ~/… paths.
    private static func shown(_ url: URL) -> String {
        (url.path as NSString).abbreviatingWithTildeInPath
    }
}
