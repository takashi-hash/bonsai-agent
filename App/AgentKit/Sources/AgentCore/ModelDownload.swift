public import Foundation
import os

/// Downloads a pack into its folder in `models` (docs/model-setup.md 4.): each file into
/// `models/.download/<pack>/`, continuing what an earlier try left there; then every file's SHA-256 is
/// checked and the files are moved into the pack's folder, so a half-downloaded pack is never
/// where the app loads from.
public struct ModelDownload: Sendable {
    public enum Phase: Sendable, Equatable {
        case downloading(done: Int64, of: Int64)
        /// All bytes are there; their SHA-256 is being checked (about 16 s).
        case verifying
    }

    typealias Fetch = @Sendable (
        _ source: URL, _ file: URL, _ size: Int64, _ progress: @escaping @Sendable (Int64) -> Void
    ) async throws -> Void

    /// Room left on the disk after the download, so the Mac does not run full.
    static let reserve: Int64 = 1_000_000_000
    /// Progress is reported at most this often (the bytes arrive in pieces of a few kB).
    static let reportInterval: Duration = .milliseconds(200)

    public let pack: ModelPack
    public let models: URL
    private let fetch: Fetch

    public init(pack: ModelPack, models: URL) {
        self.init(pack: pack, models: models, fetch: FileFetch.fetch)
    }

    init(pack: ModelPack, models: URL, fetch: @escaping Fetch) {
        self.pack = pack
        self.models = models
        self.fetch = fetch
    }

    /// Where the pack ends up.
    public var destination: URL { pack.folder(in: models) }

    var staging: URL { models.appending(path: ".download", directoryHint: .isDirectory).appending(path: pack.name) }

    /// The bytes still to download: the pack, less what an earlier try left in the staging folder.
    public var remainingBytes: Int64 {
        pack.files.reduce(0) { total, file in
            let have = Int64((try? staging.appending(path: file.name).resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0)
            return total + max(file.size - have, 0)
        }
    }

    public func run(report: @escaping @Sendable (Phase) -> Void) async throws {
        try Self.makeModelsFolder(models)
        try FileManager.default.createDirectory(at: staging, withIntermediateDirectories: true)
        let needed = remainingBytes + Self.reserve
        if let free = freeSpace(), free < needed {
            throw ModelDownloadError.notEnoughSpace(needed: needed - free)
        }

        let lastReport = OSAllocatedUnfairLock(initialState: ContinuousClock.now - Self.reportInterval)
        var done: Int64 = 0
        for file in pack.files {
            let before = done
            let total = pack.size
            try await fetch(pack.source(of: file), staging.appending(path: file.name), file.size) { bytes in
                let due = lastReport.withLock { last in
                    guard ContinuousClock.now - last >= Self.reportInterval || bytes == file.size else { return false }
                    last = .now
                    return true
                }
                if due { report(.downloading(done: before + bytes, of: total)) }
            }
            done += file.size
        }

        report(.verifying)
        for file in pack.files {
            try Task.checkCancellation()
            let fetched = staging.appending(path: file.name)
            guard try FileDigest.sha256(of: fetched) == file.sha256 else {
                try? FileManager.default.removeItem(at: fetched)
                throw ModelDownloadError.corrupt(file.name)
            }
        }

        // Only the pack's own files are replaced; anything else in its folder stays.
        try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: true)
        for file in pack.files {
            let target = destination.appending(path: file.name)
            if FileManager.default.fileExists(atPath: target.path) { try FileManager.default.removeItem(at: target) }
            try FileManager.default.moveItem(at: staging.appending(path: file.name), to: target)
        }
        try? FileManager.default.removeItem(at: staging)
        let downloads = staging.deletingLastPathComponent()
        if (try? FileManager.default.contentsOfDirectory(atPath: downloads.path))?.isEmpty == true {
            try? FileManager.default.removeItem(at: downloads)
        }
    }

    private func freeSpace() -> Int64? {
        (try? models.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]))?
            .volumeAvailableCapacityForImportantUsage
    }

    /// Makes the Models folder, kept out of Time Machine: models can be downloaded again, so it need
    /// not copy 8.6 GB each time. Also where a copy from another Mac goes, so it is done before that too.
    public static func makeModelsFolder(_ models: URL) throws {
        try FileManager.default.createDirectory(at: models, withIntermediateDirectories: true)
        var folder = models
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try folder.setResourceValues(values)
    }
}
