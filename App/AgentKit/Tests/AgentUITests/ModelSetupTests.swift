import AgentCore
import Foundation
import Synchronization
import Testing

@testable import AgentUI

/// Choosing a folder that holds the model on the setup screen.
@MainActor
struct ModelSetupTests {
    @Test func aFolderIsUsedOnlyWhenItHoldsThePack() async throws {
        let pack = ModelPack(
            name: "tiny-pack", modelType: "tiny", repository: "test/tiny-pack", revision: "main",
            files: [.init(name: "config.json", size: 21, sha256: "")])
        let models = FileManager.default.temporaryDirectory.appending(path: "setup-test-\(UUID().uuidString)")
        let chosen = Mutex<[URL?]>([])
        let setup = ModelSetup(pack: pack, models: models, folder: pack.folder(in: models)) { folder in
            chosen.withLock { $0.append(folder) }
        }
        var ready = 0
        let empty = models.appending(path: "empty")
        await setup.choose(empty) { ready += 1 }
        #expect(setup.refusal == "このフォルダは使えません: モデルがありません")

        let elsewhere = models.appending(path: "ssd/tiny-pack")
        try FileManager.default.createDirectory(at: elsewhere, withIntermediateDirectories: true)
        try Data(#"{"model_type":"tiny"}"#.utf8).write(to: elsewhere.appending(path: "config.json"))
        await setup.choose(elsewhere) { ready += 1 }
        #expect(setup.refusal == nil)
        #expect(setup.status == .ready)
        #expect(chosen.withLock { $0 } == [elsewhere])
        #expect(ready == 1)
    }

    /// A chosen folder that is gone (its drive not plugged in) is asked for, not downloaded again;
    /// the person can go back to the standard place.
    @Test func aGoneChosenFolderIsAskedForUntilThePersonGoesBack() async {
        let pack = ModelPack(name: "tiny-pack", modelType: "tiny", repository: "test/tiny-pack", revision: "main", files: [])
        let models = FileManager.default.temporaryDirectory.appending(path: "setup-test-\(UUID().uuidString)")
        let setup = ModelSetup(pack: pack, models: models, folder: URL(filePath: "/Volumes/外したSSD/tiny-pack")) { _ in }
        #expect(setup.chosenFolderIsGone)
        await setup.useStandardPlace()
        #expect(!setup.chosenFolderIsGone)
    }

    /// A Mac with too little memory is told so and cannot start a download it could not use.
    @Test func tooLittleMemoryStopsTheDownload() {
        let pack = ModelPack(
            name: "tiny-pack", modelType: "tiny", repository: "test/tiny-pack", revision: "main", files: [],
            minimumMemory: 16 << 30)
        let models = FileManager.default.temporaryDirectory.appending(path: "setup-test-\(UUID().uuidString)")
        let setup = ModelSetup(pack: pack, models: models, folder: pack.folder(in: models), memory: 8 << 30) { _ in }
        #expect(setup.lacksMemory)
        setup.startDownload {}
        #expect(setup.activity == .idle)
    }
}
