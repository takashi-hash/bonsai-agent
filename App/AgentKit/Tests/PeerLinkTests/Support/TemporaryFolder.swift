import Foundation

/// A fresh folder under the system's temporary folder, removed when the test lets go of it.
final class TemporaryFolder {
    let url = FileManager.default.temporaryDirectory.appending(path: "peerlink-test-\(UUID().uuidString)", directoryHint: .isDirectory)

    init() throws {
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    deinit {
        try? FileManager.default.removeItem(at: url)
    }

    /// Writes `contents` at `path` inside the folder and returns its URL.
    func file(_ path: String, _ contents: Data) throws -> URL {
        let file = url.appending(path: path)
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try contents.write(to: file)
        return file
    }

    /// The names in `path` inside the folder, hidden ones included, sorted.
    func names(_ path: String) -> [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: url.appending(path: path).path)) ?? []).sorted()
    }
}
