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
}
