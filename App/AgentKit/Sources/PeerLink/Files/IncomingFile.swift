import CryptoKit
import Darwin
import Foundation

/// One received file on its way in: a hidden temporary file in the session folder, created with
/// O_EXCL and O_NOFOLLOW (so it is new and not a link to somewhere else), held to its declared size
/// as the bytes come and to its SHA-256 at the end, then made non-executable and quarantined, and
/// moved to its cleaned name without replacing anything.
final class IncomingFile {
    private(set) var written: Int64 = 0
    private let info: FileInfo
    private let folder: FolderHandle
    private let temporaryName = ".partial-\(UUID().uuidString)"
    private let descriptor: Int32
    private var hash = SHA256()
    private var isOpen = true

    init(_ info: FileInfo, in folder: FolderHandle) throws {
        let descriptor = openat(folder.descriptor, temporaryName, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0o600)
        guard descriptor >= 0 else { throw Self.failure(info.name) }
        self.info = info
        self.folder = folder
        self.descriptor = descriptor
    }

    deinit {
        if isOpen { close(descriptor) }
    }

    /// Writes the next bytes; refuses any that would take the file past its declared size.
    func append(_ bytes: Data) throws {
        guard written + Int64(bytes.count) <= info.size else { throw PeerLinkError.sizeMismatch(info.name) }
        try bytes.withUnsafeBytes { buffer in
            var done = 0
            while done < buffer.count {
                let count = write(descriptor, buffer.baseAddress! + done, buffer.count - done)
                guard count > 0 else { throw Self.failure(info.name) }
                done += count
            }
        }
        hash.update(data: bytes)
        written += Int64(bytes.count)
    }

    /// Checks the size and hash, takes away execute permission, sets the quarantine flag, and moves
    /// the file to a free name. Returns where it landed.
    func finish() throws -> URL {
        guard written == info.size else { throw PeerLinkError.sizeMismatch(info.name) }
        guard FileInfo.hex(hash.finalize()) == info.sha256 else { throw PeerLinkError.hashMismatch(info.name) }
        guard fchmod(descriptor, 0o644) == 0 else { throw Self.failure(info.name) }
        isOpen = false
        guard close(descriptor) == 0 else { throw Self.failure(info.name) }
        var file = folder.url.appending(path: temporaryName)
        var quarantine = URLResourceValues()
        quarantine.quarantineProperties = [
            "LSQuarantineAgentName": "Bonsai Agent", "LSQuarantineType": "LSQuarantineTypeOtherDownload",
        ]
        try file.setResourceValues(quarantine)
        return folder.url.appending(path: try moveToFreeName())
    }

    /// Removes the temporary file (after a failure).
    func discard() {
        if isOpen {
            close(descriptor)
            isOpen = false
        }
        folder.remove(temporaryName)
    }

    /// The cleaned name, or the first of "name 2.ext", "name 3.ext", … that is free.
    private func moveToFreeName() throws -> String {
        let name = NameCleaner.fileName(info.name)
        for number in 1...1_000 {
            let candidate = number == 1 ? name : Self.numbered(name, number)
            if renameatx_np(folder.descriptor, temporaryName, folder.descriptor, candidate, UInt32(RENAME_EXCL)) == 0 {
                return candidate
            }
            guard errno == EEXIST else { throw Self.failure(info.name) }
        }
        throw PeerLinkError.cannotWrite("「\(name)」と同じ名前のファイルが多すぎます")
    }

    /// "name.ext" as "name 2.ext", shortened before the number when it would pass 255 bytes.
    private static func numbered(_ name: String, _ number: Int) -> String {
        let pathExtension = (name as NSString).pathExtension
        let suffix = " \(number)" + (pathExtension.isEmpty ? "" : "." + pathExtension)
        var stem = (name as NSString).deletingPathExtension
        while stem.utf8.count + suffix.utf8.count > 255 { stem.removeLast() }
        return stem + suffix
    }

    private static func failure(_ name: String) -> PeerLinkError {
        .cannotWrite("\(name): \(String(cString: strerror(errno)))")
    }
}
