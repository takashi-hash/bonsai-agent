import CryptoKit
import Foundation

/// Names a prelude by everything its tokens and computed state depend on: the model files, the
/// instructions, the tool definitions and the template options. A saved prelude is reused only
/// when all of them are the same.
struct PreludeKey: Hashable, Sendable {
    /// Bumped when the way a prelude is built changes, so old files are not reused.
    static let version = "prelude-1"

    let value: String

    init(modelDirectory: URL, setup: SessionSetup) {
        var parts = [Self.version, setup.instructions, Self.json(setup.tools ?? []), Self.json(setup.additionalContext)]
        parts += Self.modelFiles(in: modelDirectory)
        let digest = SHA256.hash(data: Data(parts.joined(separator: "\u{1F}").utf8))
        value = digest.prefix(16).map { String(format: "%02x", $0) }.joined()
    }

    /// Stable text for dictionaries (keys sorted).
    static func json(_ object: Any) -> String {
        let data = try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys, .fragmentsAllowed])
        return data.map { String(decoding: $0, as: UTF8.self) } ?? "\(object)"
    }

    /// The model's files with their sizes and dates, so replacing the model invalidates the key.
    static func modelFiles(in folder: URL) -> [String] {
        let keys: [URLResourceKey] = [.fileSizeKey, .contentModificationDateKey]
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: keys)) ?? []
        return files.map { file in
            let values = try? file.resourceValues(forKeys: Set(keys))
            return "\(file.lastPathComponent):\(values?.fileSize ?? 0):\(values?.contentModificationDate?.timeIntervalSince1970 ?? 0)"
        }.sorted()
    }
}
