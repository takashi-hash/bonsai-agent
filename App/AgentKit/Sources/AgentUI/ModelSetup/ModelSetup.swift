public import AgentCore
public import Foundation
import Observation

/// What the screen shows while the model's folder does not hold a pack the app can load
/// (docs/model-setup.md 3.): what is missing, and the three ways to put it there: download it into
/// the standard place, copy it there from another Mac (noticed by itself), or choose a folder
/// that holds it. Reaches the disk through AgentCore's ModelPackStatus and ModelDownload; which
/// folder the app loads from is the app's to keep (`use`).
@MainActor
@Observable
public final class ModelSetup {
    enum Activity: Equatable {
        case idle
        case downloading(done: Int64, of: Int64)
        case verifying
        case failed(String)
    }

    /// How often the folders are looked at while the person copies the pack in.
    static let lookInterval: Duration = .seconds(2)

    let pack: ModelPack
    /// The pack's folder in the standard place, where downloads and copies go.
    let standardFolder: URL
    /// The folder the app loads from now: the standard one, or one the person chose.
    private(set) var folder: URL
    private(set) var status: ModelPackStatus
    private(set) var activity: Activity = .idle
    /// Why the folder the person chose cannot be used; nil when nothing was refused.
    private(set) var refusal: String?

    private let download: ModelDownload
    private let use: @Sendable (URL?) async -> Void
    private var downloading: Task<Void, Never>?
    /// The last look found a ready pack with this date on its weights; a second look with the
    /// same date means the copy is finished.
    private var lastReady: (folder: URL, modified: Date?)?

    /// - models: the standard Models folder.
    /// - folder: the folder the app loads from now.
    /// - use: makes the app load from a folder from now on, and remembers it; nil is the standard place.
    public init(pack: ModelPack, models: URL, folder: URL, use: @escaping @Sendable (URL?) async -> Void) {
        self.pack = pack
        self.standardFolder = pack.folder(in: models)
        self.folder = folder
        self.status = ModelPackStatus.check(folder, for: pack)
        self.download = ModelDownload(pack: pack, models: models)
        self.use = use
    }

    /// The standard Models folder, where a copy from another Mac goes.
    var models: URL { standardFolder.deletingLastPathComponent() }

    /// The bytes a download still has to fetch (less when an earlier one was stopped).
    var remainingBytes: Int64 { download.remainingBytes }

    /// Downloads the pack into the standard place, then loads from there. Stopping keeps what came,
    /// so the next download continues.
    func startDownload(onReady: @escaping @MainActor () -> Void) {
        guard downloading == nil else { return }
        refusal = nil
        activity = .downloading(done: pack.size - download.remainingBytes, of: pack.size)
        let download = download
        downloading = Task {
            do {
                try await download.run { phase in
                    Task { @MainActor in self.show(phase) }
                }
                activity = .idle
                downloading = nil
                await use(nil)
                folder = standardFolder
                status = .ready
                onReady()
            } catch is CancellationError {
                activity = .idle
                downloading = nil
            } catch {
                activity = .failed("\(error)")
                downloading = nil
            }
        }
    }

    func stopDownload() {
        downloading?.cancel()
    }

    /// Loads from `chosen` from now on when it holds the pack; otherwise says why not.
    func choose(_ chosen: URL, onReady: @escaping @MainActor () -> Void) async {
        let checked = ModelPackStatus.check(chosen, for: pack)
        guard checked == .ready else {
            refusal = "このフォルダは使えません: \(checked.summary)"
            return
        }
        refusal = nil
        await use(chosen == standardFolder ? nil : chosen)
        folder = chosen
        status = .ready
        onReady()
    }

    /// Looks at the folders every two seconds until the pack is complete in one of them (copied in
    /// from another Mac, or by hand), then loads from it. Ends when the task is cancelled.
    func watch(onReady: @escaping @MainActor () -> Void) async {
        while !Task.isCancelled {
            if downloading == nil, let ready = look() {
                if ready != folder { await use(ready == standardFolder ? nil : ready) }
                folder = ready
                status = .ready
                onReady()
                return
            }
            try? await Task.sleep(for: Self.lookInterval)
        }
    }

    /// The folder that holds a complete pack, seen the same on two looks in a row; nil until then.
    private func look() -> URL? {
        status = ModelPackStatus.check(folder, for: pack)
        let ready: URL? =
            if status == .ready { folder }
            else if folder != standardFolder, ModelPackStatus.check(standardFolder, for: pack) == .ready { standardFolder }
            else { nil }
        guard let ready else {
            lastReady = nil
            return nil
        }
        let modified = (try? ready.appending(path: pack.files.last?.name ?? "").resourceValues(forKeys: [.contentModificationDateKey]))?
            .contentModificationDate
        defer { lastReady = (ready, modified) }
        return lastReady?.folder == ready && lastReady?.modified == modified ? ready : nil
    }

    private func show(_ phase: ModelDownload.Phase) {
        // Reports hop to the main actor one by one, so a late byte count may come after the check began.
        guard downloading != nil, activity != .verifying else { return }
        switch phase {
        case .downloading(let done, let total): activity = .downloading(done: done, of: total)
        case .verifying: activity = .verifying
        }
    }
}
