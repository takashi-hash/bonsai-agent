import AgentCore
import AgentFiles
import Foundation
import Testing

@testable import AgentApp
@testable import AgentUI
@testable import PeerLink

/// What "アプリのデータを消す" removes, and what it leaves.
@MainActor
struct AppDataEraserTests {
    private static let pack = ModelPack(
        name: "tiny-pack", modelType: "tiny", repository: "test/tiny-pack", revision: "main",
        files: [.init(name: "weights.bin", size: 4, sha256: "")])

    /// Everything the app made goes (definitions to the Trash, the rest for good); what the person
    /// put in the app's folder stays and is named.
    @Test func everythingLeavesOnlyThePersonsOwnFiles() async throws {
        let test = TestPlaces()
        for path in [
            "library/Conversations/会話.json", "library/History/A1B2C3D4-0000-0000-0000-000000000000-memo.md",
            "library/Models/tiny-pack/weights.bin", "library/Models/tiny-pack/README.md", "library/Agents/reader.md", "library/設計メモ.md",
            "WebKit/cookies", "NetCache/Cache.db", "settings.plist",
        ] { try test.put(path) }
        let calls = Calls()
        let eraser = AppDataEraser(places: test.places(pack: Self.pack), system: test.system(calls, keys: InMemoryKeyStore()))

        #expect(
            eraser.items(in: .everything).map(\.name)
                == ["モデル", "会話", "書き換え前の写し", "アプリの中のブラウザのデータ", "通信のキャッシュ", "定義ファイル（Agents）", "設定"])
        let result = try await eraser.erase(.everything)

        #expect(result.keptFiles == ["設計メモ.md"])
        // The standard model folder goes whole (its README too); the WebKit and cache folders too.
        #expect(test.contents("library") == ["設計メモ.md"])
        #expect(!test.contents("").contains("WebKit") && !test.contents("").contains("NetCache"))
        #expect(test.contents("trash") == ["Agents"])
        #expect(calls.made == ["site data", "network cache", "settings"])
        #expect(eraser.hasErased)
    }

    /// The keys for other Macs (this Mac's identity, the Macs it paired with and which of them
    /// answer without confirmation) go with the conversations, before the Mac is handed on. They
    /// are keychain items, not a file: only the key store removes them, and no file is trashed or
    /// removed for them.
    @Test func theKeysForOtherMacsGoThroughTheKeyStoreOnly() async throws {
        let test = TestPlaces()
        try test.put("library/設計メモ.md")
        let keys = InMemoryKeyStore()
        let identity = try DeviceIdentity.loadOrCreate(in: keys)
        let other = try DeviceIdentity.loadOrCreate(in: InMemoryKeyStore())
        try PeerStore(store: keys).add(PairedPeer(deviceID: other.deviceID, name: "Mac B", key: other.key, pairedAt: .now))
        try ReturnsWithoutConfirmation(store: keys).set(true, for: other.deviceID)
        let calls = Calls()
        let eraser = AppDataEraser(places: test.places(pack: Self.pack), system: test.system(calls, keys: keys))

        #expect(eraser.items(in: .conversations).map(\.place) == [.keychain])
        _ = try await eraser.erase(.conversations)

        #expect(try PeerStore(store: keys).all.isEmpty && ReturnsWithoutConfirmation(store: keys).all.isEmpty)
        #expect(try DeviceIdentity.loadOrCreate(in: keys).deviceID != identity.deviceID)
        #expect(calls.made.isEmpty && test.contents("trash").isEmpty)
        #expect(test.contents("") == ["library"] && test.contents("library") == ["設計メモ.md"])
    }

    /// A folder the person chose may hold other things: only the pack's files go.
    @Test func theModelGoesFromAChosenFolderWithoutWhatElseIsThere() async throws {
        let test = TestPlaces()
        try test.put("ssd/tiny-pack/weights.bin")
        try test.put("ssd/tiny-pack/写真.jpg")
        let places = test.places(pack: Self.pack, modelFolder: test.root.appending(path: "ssd/tiny-pack"))
        let eraser = AppDataEraser(places: places, system: test.system(Calls(), keys: InMemoryKeyStore()))

        _ = try await eraser.erase(.model)
        #expect(test.contents("ssd/tiny-pack") == ["写真.jpg"])
    }
}

/// A throwaway home for the eraser: the app's folder, a Trash, and the system's parts recorded.
private struct TestPlaces {
    let root = FileManager.default.temporaryDirectory.appending(path: "eraser-test-\(UUID().uuidString)")

    /// Writes a small file at `path` under the throwaway home.
    func put(_ path: String) throws {
        let url = root.appending(path: path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("中身".utf8).write(to: url)
    }

    func contents(_ path: String) -> [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: root.appending(path: path).path)) ?? []).sorted()
    }

    func places(pack: ModelPack, modelFolder: URL? = nil) -> AppDataEraser.Places {
        let library = root.appending(path: "library")
        return .init(
            library: library, modelFolder: { modelFolder ?? library.appending(path: "Models/tiny-pack") }, models: library.appending(path: "Models"),
            pack: pack, conversations: library.appending(path: "Conversations"), history: library.appending(path: "History"),
            prelude: root.appending(path: "Caches/Prelude"), siteData: root.appending(path: "WebKit"),
            networkCache: root.appending(path: "NetCache"), settings: root.appending(path: "settings.plist"))
    }

    func system(_ calls: Calls, keys: any KeyStore) -> AppDataEraser.System {
        let trash = root.appending(path: "trash")
        return .init(
            removeSiteData: { calls.add("site data") }, removeNetworkCache: { calls.add("network cache") },
            removeSettings: { calls.add("settings") },
            trash: { url in
                try FileManager.default.createDirectory(at: trash, withIntermediateDirectories: true)
                try FileManager.default.moveItem(at: url, to: trash.appending(path: url.lastPathComponent))
            }, keys: keys)
    }
}

@MainActor
private final class Calls {
    private(set) var made: [String] = []
    func add(_ call: String) { made.append(call) }
}
