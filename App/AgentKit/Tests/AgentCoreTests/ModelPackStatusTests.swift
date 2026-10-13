import AgentCore
import Foundation
import Testing

/// What a folder needs to hold before the model is loaded from it.
struct ModelPackStatusTests {
    @Test func aFolderIsReadyOnlyWithEveryFileAtItsSize() throws {
        let folder = TinyPack.pack.folder(in: TinyPack.models())
        #expect(ModelPackStatus.check(folder, for: TinyPack.pack) == .missing)

        try TinyPack.put("config.json", in: folder)
        try TinyPack.put("weights.bin", in: folder, text: "0123")
        #expect(
            ModelPackStatus.check(folder, for: TinyPack.pack) == .incomplete([.wrongSize("weights.bin", have: 4, need: 10)]))

        try TinyPack.put("weights.bin", in: folder)
        // Other files of the published pack may be there or not.
        try TinyPack.put("README.md", in: folder, text: "読んでね")
        #expect(ModelPackStatus.check(folder, for: TinyPack.pack) == .ready)
    }

    @Test func anotherModelIsNamed() throws {
        let folder = TinyPack.pack.folder(in: TinyPack.models())
        try TinyPack.put("config.json", in: folder, text: #"{"model_type":"llama"}"#)
        #expect(ModelPackStatus.check(folder, for: TinyPack.pack) == .otherModel("llama"))
    }
}
