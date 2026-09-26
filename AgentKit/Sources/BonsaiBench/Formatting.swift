import AgentCore
import Foundation

/// How BonsaiBench prints numbers.
enum Formatting {
    static func seconds(_ value: Double) -> String { String(format: "%.2f s", value) }

    static func gigabytes(_ bytes: Int) -> String { String(format: "%.2f GB", Double(bytes) / 1e9) }

    static func memory() -> String {
        let usage = MemoryUsage.current()
        return "active \(gigabytes(usage.activeBytes)) / peak \(gigabytes(usage.peakBytes))"
    }

    /// One line, cut to `limit` characters.
    static func line(_ text: String, limit: Int) -> String {
        let oneLine = text.replacingOccurrences(of: "\n", with: " ")
        return oneLine.count > limit ? String(oneLine.prefix(limit)) + "…" : oneLine
    }
}
