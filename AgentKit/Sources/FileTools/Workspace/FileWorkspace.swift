import Foundation
import ToolKit

/// The file tools' only way to the disk. A tool gets every URL through `readable`, and makes every
/// change through the change methods below, which first check `FileAccess` (asking the person when
/// needed) and then change through `FileChanges`, so the change can be taken back.
public struct FileWorkspace: Sendable {
    public let access: FileAccess
    public let changes: FileChanges

    /// - home: the folder the agent may look anywhere in.
    /// - folders: the working folders; the first one is where relative paths start.
    public init(home: URL, folders: any WorkingFolders, approver: any Approver, changes: FileChanges) {
        access = FileAccess(home: home, folders: folders, approver: approver)
        self.changes = changes
    }

    // MARK: Looking

    /// How paths are named now (the working folders can change at any time).
    public func names() async -> PathNames {
        await access.names()
    }

    /// The URL of a path the model wrote, if it may be looked at.
    public func readable(_ path: String) async throws -> URL {
        let url = await names().url(path)
        try await access.checkReadable(url)
        return url
    }

    /// How the model sees a path.
    public func shown(_ url: URL) async -> String {
        await names().shown(url)
    }

    /// The working folders as the model should write them (~/…), the main folder first.
    public func workingFolderNames() async -> [String] {
        let names = await names()
        return await access.workingFolders().map(names.fromHome)
    }

    // MARK: Changing

    func createFile(_ url: URL, write: @Sendable (URL) async throws -> Void) async throws {
        try await access.checkChangeable(url, action: "ファイルを作る", changesExisting: false)
        try await changes.createFile(url, write: write)
    }

    func editFile(_ url: URL, write: @Sendable (URL) async throws -> Void) async throws {
        try await access.checkChangeable(url, action: "ファイルを書き換える", changesExisting: true)
        try await changes.editFile(url, write: write)
    }

    func move(_ source: URL, to destination: URL) async throws {
        try await access.checkChangeable(source, action: "移動する", changesExisting: true)
        try await access.checkChangeable(destination, action: "移動する", changesExisting: false)
        try await changes.move(source, to: destination)
    }

    func makeFolder(_ url: URL) async throws {
        try await access.checkChangeable(url, action: "フォルダを作る", changesExisting: false)
        try await changes.makeFolder(url)
    }

    func moveToTrash(_ url: URL) async throws {
        try await access.checkChangeable(url, action: "ゴミ箱に移す", changesExisting: true)
        try await changes.moveToTrash(url)
    }
}
