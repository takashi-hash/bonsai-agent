import Foundation
import ToolKit

/// The file tools' only way to the disk. A tool gets every URL through `readable`, and makes every
/// change through the change methods below, which first check `FileAccess` (asking the person when
/// needed) and then change through `FileChanges`, so the change can be taken back.
public struct FileWorkspace: Sendable {
    public let access: FileAccess
    public let changes: FileChanges
    /// What it was made on, for tools that are not file tools but follow the same folders and
    /// cards (a command from a definition file runs in the first working folder, reads "~/" as
    /// this home and asks through the same cards).
    public let home: URL
    public let folders: any WorkingFolders
    public let approver: any Approver

    /// - home: the folder the agent may look anywhere in.
    /// - folders: the working folders; the first one is where relative paths start.
    public init(home: URL, folders: any WorkingFolders, approver: any Approver, changes: FileChanges) {
        access = FileAccess(home: home, folders: folders, approver: approver)
        self.changes = changes
        self.home = home
        self.folders = folders
        self.approver = approver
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

    /// The existing file at a path the model wrote, if it may go to another Mac with a request
    /// (FileAccess.checkSendable); nil when the path names no file (nothing, or a folder), so it is
    /// only a word.
    /// - Throws: FileToolError why the file stays here: outside the working folders, or through a
    ///   symbolic link.
    public func fileToSend(_ path: String) async throws -> URL? {
        let url = await names().url(path)
        var isFolder: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isFolder), !isFolder.boolValue else { return nil }
        try await access.checkSendable(url)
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
        try await access.checkChangeable(url, action: "ファイルを作る", kind: .adds)
        try await changes.createFile(url, write: write)
    }

    func editFile(_ url: URL, write: @Sendable (URL) async throws -> Void) async throws {
        try await access.checkChangeable(url, action: "ファイルを書き換える", kind: .rewrites)
        try await changes.editFile(url, write: write)
    }

    func move(_ source: URL, to destination: URL) async throws {
        try await access.checkMovable(source, to: destination)
        try await changes.move(source, to: destination)
    }

    func makeFolder(_ url: URL) async throws {
        try await access.checkChangeable(url, action: "フォルダを作る", kind: .adds)
        try await changes.makeFolder(url)
    }

    func moveToTrash(_ url: URL) async throws {
        try await access.checkChangeable(url, action: "ゴミ箱に移す", kind: .removes)
        try await changes.moveToTrash(url)
    }
}
