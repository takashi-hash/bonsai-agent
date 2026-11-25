import Foundation

/// Saves the files that come with a message from another Mac into `<folder>/received/<short id>/`
/// (the session's short id, `shortID`),
/// so that nothing the other side names or sends lands anywhere else, replaces anything, or runs:
/// - names are cleaned (NameCleaner) and never replace a file (IncomingFile);
/// - `received` and the session folder are entered without following symbolic links, and each file
///   is written to a new temporary file there, then moved to its name;
/// - the declared sizes must fit the session's quota and leave `reserve` bytes free on the disk;
///   each file must match its declared size and SHA-256;
/// - a file that fails is removed, and so are the files of the same message saved before it;
/// - saved files cannot be executed and carry the quarantine flag, so Gatekeeper checks them first.
///
/// It lives here, not in FileTools, because it is not a model tool: nothing the model asked for is
/// changed, so there is nothing to undo, and the rules follow the wire (declared size and hash).
public struct ReceivedFileWriter: Sendable {
    /// The folder's name; reading from it counts as reading untrusted text.
    public static let folderName = "received"

    let folder: URL
    let quota: Int64
    let reserve: Int64

    public init(folder: URL, quota: Int64 = PeerLimits.sessionQuota, reserve: Int64 = PeerLimits.freeSpaceReserve) {
        self.folder = folder
        self.quota = quota
        self.reserve = reserve
    }

    /// Where a session's files go.
    public func folder(for session: UUID) -> URL {
        folder.appending(path: "\(Self.folderName)/\(Self.shortID(session))", directoryHint: .isDirectory)
    }

    /// A session's folder name: the first 8 hex digits of its id, short enough to read in a path
    /// the person and the model see. Two sessions that share them share a folder; the files still
    /// never replace each other (IncomingFile).
    public static func shortID(_ session: UUID) -> String {
        String(session.uuidString.prefix(8)).lowercased()
    }

    /// A saved file's path from `folder` (`received/<short id>/<name>`), as the model reads it.
    public static func path(of file: URL, session: UUID) -> String {
        "\(folderName)/\(shortID(session))/\(file.lastPathComponent)"
    }

    /// Receives the files of one message, in order, asking `next` for the bytes of a file (by index)
    /// from an offset on. Returns where each file landed.
    func receive(_ files: [FileInfo], session: UUID, next: (Int, Int64) async throws -> Data) async throws -> [URL] {
        guard !files.isEmpty else { return [] }
        let sessionFolder = try FolderHandle(folder).subfolder(Self.folderName).subfolder(Self.shortID(session))
        try checkRoom(for: files, in: sessionFolder)
        var saved: [URL] = []
        do {
            for (index, info) in files.enumerated() {
                let file = try IncomingFile(info, in: sessionFolder)
                do {
                    while file.written < info.size {
                        try file.append(try await next(index, file.written))
                    }
                    saved.append(try file.finish())
                } catch {
                    file.discard()
                    throw error
                }
            }
            return saved
        } catch {
            for url in saved { sessionFolder.remove(url.lastPathComponent) }
            throw error
        }
    }

    private func checkRoom(for files: [FileInfo], in sessionFolder: FolderHandle) throws {
        var declared: Int64 = 0
        for file in files {
            let (sum, overflow) = declared.addingReportingOverflow(file.size)
            guard !overflow else { throw PeerLinkError.quotaExceeded }
            declared = sum
        }
        let present = try FileManager.default.contentsOfDirectory(at: sessionFolder.url, includingPropertiesForKeys: [.fileSizeKey])
        let used = try present.reduce(Int64(0)) { $0 + Int64(try $1.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0) }
        guard declared <= quota - used else { throw PeerLinkError.quotaExceeded }
        let free = try folder.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
            .volumeAvailableCapacityForImportantUsage ?? 0
        guard declared <= free - reserve else { throw PeerLinkError.notEnoughSpace }
    }
}
