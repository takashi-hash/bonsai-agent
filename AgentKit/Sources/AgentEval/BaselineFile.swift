import EvalKit
import Foundation

/// Reads and replaces Evals/baseline.json, the accepted run every new run is compared with.
enum BaselineFile {
    static func load(_ url: URL) -> RunSummary? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(RunSummary.self, from: data)
    }

    static func save(summaryAt source: URL, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? FileManager.default.removeItem(at: url)
        try FileManager.default.copyItem(at: source, to: url)
    }
}
