import Foundation
import MLXLMCommon

/// Keeps preludes so each is built once: in memory, and in a folder when one is given, so the
/// first conversation after a restart is fast too. Each agent (the parent, every child) has its
/// own; memory holds only the ones used last (about 200 MB each), the others are read from the
/// folder again. Only the newest few files are kept.
actor PreludeStore {
    /// The parent, the web child and the procedures' asks each have one; room for a few more before
    /// an old one is dropped (a dropped one costs about 14 s to compute again).
    static let filesKept = 5
    static let keptInMemory = 2

    let folder: URL?
    /// Nil values are remembered too: the start was too short to be worth a prelude.
    private var known: [PreludeKey: Prelude?] = [:]
    /// The keys in `known`, the one used last at the end.
    private var used: [PreludeKey] = []
    private var building: [PreludeKey: Task<Prelude?, Error>] = [:]

    init(folder: URL?) {
        self.folder = folder
    }

    func prelude(for key: PreludeKey, build: @escaping @Sendable () async throws -> Prelude?) async throws -> Prelude? {
        if let prelude = known[key] {
            markUsed(key)
            return prelude
        }
        if let task = building[key] { return try await task.value }
        let task = Task { () -> Prelude? in
            if let saved = load(key) { return saved }
            let built = try await build()
            if let built { save(built, as: key) }
            return built
        }
        building[key] = task
        defer { building[key] = nil }
        let prelude = try await task.value
        known[key] = prelude
        markUsed(key)
        return prelude
    }

    private func markUsed(_ key: PreludeKey) {
        used.removeAll { $0 == key }
        used.append(key)
        while used.count > Self.keptInMemory {
            known[used.removeFirst()] = nil
        }
    }

    private func file(for key: PreludeKey) -> URL? {
        folder?.appending(path: "\(key.value).safetensors")
    }

    /// A saved prelude, or nil when there is none or it is unusable (it is then rebuilt).
    private func load(_ key: PreludeKey) -> Prelude? {
        guard let url = file(for: key), FileManager.default.fileExists(atPath: url.path) else { return nil }
        if let snapshot = try? loadPromptCacheSnapshot(url: url),
            let tokens = snapshot.metadata["tokens"]?.split(separator: ",").compactMap({ Int($0) })
        {
            let prelude = Prelude(tokens: tokens, cache: snapshot.cache, state: snapshot.state)
            if prelude.isConsistent { return prelude }
        }
        try? FileManager.default.removeItem(at: url)
        return nil
    }

    /// Saving is only a speed-up: a failure leaves the prelude in memory.
    private func save(_ prelude: Prelude, as key: PreludeKey) {
        guard let folder, let url = file(for: key) else { return }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let snapshot = prelude.snapshot
        let tokens = prelude.tokens.map(String.init).joined(separator: ",")
        try? savePromptCache(url: url, cache: snapshot.cache, metadata: ["tokens": tokens], state: snapshot.state)
        removeOldFiles(in: folder)
    }

    private func removeOldFiles(in folder: URL) {
        let files = (try? FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
        let newestFirst = files.filter { $0.pathExtension == "safetensors" }.sorted {
            let first = (try? $0.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast
            let second = (try? $1.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast
            return first > second
        }
        for old in newestFirst.dropFirst(Self.filesKept) {
            try? FileManager.default.removeItem(at: old)
        }
    }
}
