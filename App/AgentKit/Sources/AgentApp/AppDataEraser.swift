import AgentCore
import AgentFiles
import AgentUI
import Foundation

/// Knows where the app keeps its data (docs/uninstall.md 2.) and removes it by scope: only the
/// places the app makes, never the working folders or files the person put in the app's folder
/// themselves. What may hold patients' details or logins, and what can be fetched again, is removed
/// for good; the person's definitions go to the Trash.
@MainActor
final class AppDataEraser: AppDataErasing {
    struct Places {
        /// The app's folder (~/Library/Application Support/BonsaiAgent).
        let library: URL
        /// The folder the model is loaded from (read when needed: the person may choose another one
        /// on the setup screen), and the standard Models folder (for half-done downloads).
        let modelFolder: @MainActor () -> URL
        let models: URL
        let pack: ModelPack
        let conversations: URL
        let history: URL
        /// The computed starts of conversations.
        let prelude: URL
        /// Shown for the browser's data, the network cache and the settings, which are removed
        /// through the system rather than as files.
        let siteData: URL
        let networkCache: URL
        let settings: URL
    }

    /// The system's parts, which tests stand in for.
    struct System {
        var removeSiteData: @MainActor () async -> Void
        var removeNetworkCache: @MainActor () -> Void
        var removeSettings: @MainActor () -> Void
        var trash: (URL) throws -> Void
    }

    private let places: Places
    private let system: System
    /// Set once something was removed: the app then quits without saving the conversation again.
    private(set) var hasErased = false
    /// The settings were removed: the system writes window positions into them as the app quits, so
    /// `finish` removes them once more then.
    private var erasedSettings = false

    init(places: Places, system: System) {
        self.places = places
        self.system = system
    }

    var definitionsFolder: URL { places.library }

    var locations: [URL] {
        let caches = places.prelude.deletingLastPathComponent()
        return [places.library] + (caches.path.hasPrefix(places.library.path) ? [] : [caches]) + [places.networkCache, places.siteData, places.settings]
    }

    func items(in scope: DataScope) -> [DataItem] {
        var items: [DataItem] = []
        if scope != .conversations {
            let modelBytes = (modelFolderIsOurs ? Self.size(of: places.modelFolder()) : modelFiles.reduce(0) { $0 + Self.size(of: $1) })
                + Self.size(of: staging)
            if modelBytes > 0 { items.append(DataItem(name: "モデル", location: places.modelFolder(), bytes: modelBytes, disposal: .delete)) }
        }
        if scope != .model {
            items += [
                DataItem(name: "会話", location: places.conversations, bytes: Self.size(of: places.conversations), disposal: .delete),
                DataItem(name: "書き換え前の写し", location: places.history, bytes: Self.size(of: places.history), disposal: .delete),
                DataItem(name: "指示文の計算結果（キャッシュ）", location: places.prelude, bytes: Self.size(of: places.prelude), disposal: .delete),
                DataItem(name: "アプリの中のブラウザのデータ", location: places.siteData, bytes: Self.size(of: places.siteData), disposal: .delete),
                DataItem(name: "通信のキャッシュ", location: places.networkCache, bytes: Self.size(of: places.networkCache), disposal: .delete),
            ].filter { Self.exists($0.location) }
        }
        if scope == .everything {
            items += DefinitionKind.allCases.map { kind in
                let folder = kind.folder(in: places.library)
                return DataItem(name: "定義ファイル（\(kind.folder)）", location: folder, bytes: Self.size(of: folder), disposal: .trash)
            }.filter { Self.exists($0.location) }
            if Self.exists(places.settings) {
                items.append(DataItem(name: "設定", location: places.settings, bytes: Self.size(of: places.settings), disposal: .delete))
            }
        }
        return items
    }

    func erase(_ scope: DataScope) async throws -> ErasureResult {
        let items = items(in: scope)
        hasErased = true
        for item in items {
            switch item.location {
            case places.modelFolder():
                if modelFolderIsOurs {
                    // The standard place is the app's: all of the pack's folder goes (README, its runtime).
                    try FileManager.default.removeItem(at: places.modelFolder())
                } else {
                    // Only the pack's files: a folder the person chose may hold other things.
                    for file in modelFiles { try FileManager.default.removeItem(at: file) }
                }
                try? FileManager.default.removeItem(at: staging)
                Self.removeIfEmpty(staging.deletingLastPathComponent())
                Self.removeIfEmpty(places.modelFolder())
                Self.removeIfEmpty(places.models)
            case places.siteData:
                await system.removeSiteData()
                // The data store keeps some files of its own (its search history among them). The app
                // quits right after, so the folder can go too.
                try? FileManager.default.removeItem(at: places.siteData)
            case places.networkCache:
                system.removeNetworkCache()
                try? FileManager.default.removeItem(at: places.networkCache)
            case places.settings:
                system.removeSettings()
                erasedSettings = true
            default:
                if item.disposal == .trash {
                    try system.trash(item.location)
                } else {
                    try FileManager.default.removeItem(at: item.location)
                }
            }
        }
        Self.removeIfEmpty(places.prelude.deletingLastPathComponent())
        return ErasureResult(freedBytes: items.filter { $0.disposal == .delete }.reduce(0) { $0 + $1.bytes }, keptFiles: keptFiles)
    }

    /// Called as the app quits: removes again what the system wrote back after `erase`.
    func finish() {
        if erasedSettings { system.removeSettings() }
    }

    /// What the person put in the app's folder themselves: everything there the app does not make.
    var keptFiles: [String] {
        var made = Set(DefinitionKind.allCases.map(\.folder) + [places.models, places.conversations, places.history].map(\.lastPathComponent))
        // A copy with its own library keeps its caches there too.
        let library = places.library.path + "/"
        if places.prelude.path.hasPrefix(library), let top = places.prelude.path.dropFirst(library.count).split(separator: "/").first {
            made.insert(String(top))
        }
        let names = (try? FileManager.default.contentsOfDirectory(atPath: places.library.path)) ?? []
        return names.filter { !$0.hasPrefix(".") && !made.contains($0) }.sorted()
    }

    /// Whether the model is in the standard place (the app's own folder) rather than one the person chose.
    private var modelFolderIsOurs: Bool {
        places.modelFolder().standardizedFileURL == places.pack.folder(in: places.models).standardizedFileURL
    }

    /// The pack's files in the model's folder, those that are there.
    private var modelFiles: [URL] {
        let folder = places.modelFolder()
        return places.pack.downloads.map { folder.appending(path: $0.name) }.filter(Self.exists)
    }

    /// A download stopped half way.
    private var staging: URL {
        places.models.appending(path: ".download").appending(path: places.pack.name)
    }

    private static func exists(_ url: URL) -> Bool {
        FileManager.default.fileExists(atPath: url.path)
    }

    private static func removeIfEmpty(_ folder: URL) {
        if (try? FileManager.default.contentsOfDirectory(atPath: folder.path))?.isEmpty == true {
            try? FileManager.default.removeItem(at: folder)
        }
    }

    /// Bytes on disk of a file, or of everything in a folder.
    static func size(of url: URL) -> Int64 {
        let keys: Set<URLResourceKey> = [.totalFileAllocatedSizeKey, .isRegularFileKey]
        guard let values = try? url.resourceValues(forKeys: keys) else { return 0 }
        if values.isRegularFile == true { return Int64(values.totalFileAllocatedSize ?? 0) }
        guard let enumerator = FileManager.default.enumerator(at: url, includingPropertiesForKeys: Array(keys)) else { return 0 }
        return enumerator.reduce(Int64(0)) { total, item in
            guard let file = item as? URL, let values = try? file.resourceValues(forKeys: keys), values.isRegularFile == true else { return total }
            return total + Int64(values.totalFileAllocatedSize ?? 0)
        }
    }
}
