import CryptoKit
import Foundation

/// A file being sent: read once for its size and SHA-256, which go with the message, then again in
/// chunks after it. If the file changes in between, the other side's check of the hash fails.
struct OutgoingFile {
    let url: URL
    let info: FileInfo

    init(_ url: URL) throws {
        var hash = SHA256()
        var size: Int64 = 0
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        while let bytes = try handle.read(upToCount: PeerLimits.chunkBytes), !bytes.isEmpty {
            hash.update(data: bytes)
            size += Int64(bytes.count)
        }
        self.url = url
        info = FileInfo(name: url.lastPathComponent, size: size, sha256: FileInfo.hex(hash.finalize()))
    }

    /// Hands the bytes to `send` chunk by chunk with their offsets, up to the size announced.
    func chunks(_ send: (Int64, Data) async throws -> Void) async throws {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var offset: Int64 = 0
        while offset < info.size {
            guard let bytes = try handle.read(upToCount: Int(min(Int64(PeerLimits.chunkBytes), info.size - offset))), !bytes.isEmpty
            else { throw PeerLinkError.sizeMismatch(info.name) }
            try await send(offset, bytes)
            offset += Int64(bytes.count)
        }
    }
}
