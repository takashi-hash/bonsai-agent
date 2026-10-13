import CryptoKit
import Foundation

/// The SHA-256 of a file, read in pieces (the model's 8.6 GB take about 16 s on an M1 Max).
enum FileDigest {
    static func sha256(of file: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: file)
        defer { try? handle.close() }
        var hasher = SHA256()
        while true {
            let piece = try autoreleasepool { try handle.read(upToCount: 16 << 20) }
            guard let piece, !piece.isEmpty else { break }
            hasher.update(data: piece)
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }
}
