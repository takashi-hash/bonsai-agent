@testable import AgentCore
import Foundation
import Synchronization
import Testing

/// Fetching a pack, checking its files and putting them where the model is loaded from. The
/// network is stood in for by a fetch that writes the bytes it is told to.
struct ModelDownloadTests {
    /// The notice comes along, though a folder is ready without it.
    @Test func checkedFilesEndUpInThePacksFolder() async throws {
        let models = TinyPack.models()
        let download = ModelDownload(pack: TinyPack.pack, models: models, fetch: Self.serving(TinyPack.contents))
        let phases = Mutex<[ModelDownload.Phase]>([])
        try await download.run { phase in phases.withLock { $0.append(phase) } }

        #expect(ModelPackStatus.check(download.destination, for: TinyPack.pack) == .ready)
        #expect(FileManager.default.fileExists(atPath: download.destination.appending(path: "NOTICE").path))
        #expect(!FileManager.default.fileExists(atPath: download.staging.path))
        #expect(phases.withLock { $0 }.suffix(2) == [.downloading(done: 42, of: 42), .verifying])
    }

    /// A file whose contents are not the published ones is removed (the next try fetches it again)
    /// and nothing reaches the pack's folder.
    @Test func aWrongFileIsRemovedAndNothingIsPutInPlace() async throws {
        let models = TinyPack.models()
        var served = TinyPack.contents
        served["weights.bin"] = "9876543210"
        let download = ModelDownload(pack: TinyPack.pack, models: models, fetch: Self.serving(served))

        await #expect(throws: ModelDownloadError.corrupt("weights.bin")) { try await download.run { _ in } }
        #expect(ModelPackStatus.check(download.destination, for: TinyPack.pack) == .missing)
        #expect(!FileManager.default.fileExists(atPath: download.staging.appending(path: "weights.bin").path))
        #expect(download.remainingBytes == 10)
    }

    /// A fetch that writes `contents[file name]` and reports its size.
    private static func serving(_ contents: [String: String]) -> ModelDownload.Fetch {
        { source, file, _, progress in
            let data = Data(contents[source.lastPathComponent]!.utf8)
            try data.write(to: file)
            progress(Int64(data.count))
        }
    }
}
