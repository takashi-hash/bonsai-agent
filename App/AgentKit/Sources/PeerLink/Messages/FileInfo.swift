import CryptoKit
import Foundation

/// A file as its message announces it, before its chunks follow: the name it had on the sending
/// Mac (cleaned before use), its size and its SHA-256. The receiver holds the chunks to both.
struct FileInfo: Codable, Equatable, Sendable {
    let name: String
    let size: Int64
    /// Lowercase hex.
    let sha256: String

    /// A size that is not negative and a SHA-256 of 64 lowercase hex digits.
    var isWellFormed: Bool {
        size >= 0 && sha256.utf8.count == 64 && sha256.utf8.allSatisfy { (0x30...0x39).contains($0) || (0x61...0x66).contains($0) }
    }

    /// A digest written the way `sha256` holds it.
    static func hex(_ digest: SHA256.Digest) -> String {
        digest.map { String(format: "%02x", $0) }.joined()
    }

    /// Takes the file's bytes from `next` (asked for those from an offset on), chunk by chunk, up to
    /// its declared size, handing each chunk to `take`: the one way a receiver goes through a file's
    /// chunks, whether it saves them (ReceivedFileWriter) or skips them (a copy, PeerConnection).
    func readChunks(from next: (Int64) async throws -> Data, into take: (Data) throws -> Void) async throws {
        var offset: Int64 = 0
        while offset < size {
            let bytes = try await next(offset)
            try take(bytes)
            offset += Int64(bytes.count)
        }
    }
}
