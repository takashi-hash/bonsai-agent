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
}
