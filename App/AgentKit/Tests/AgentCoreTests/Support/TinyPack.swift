import AgentCore
import Foundation

/// A two-file stand-in for the model's pack (and a notice beside it), with the files' published
/// contents, and a throwaway Models folder to put it in.
enum TinyPack {
    static let contents = ["config.json": #"{"model_type":"tiny"}"#, "weights.bin": "0123456789", "NOTICE": "tiny notice"]

    static let pack = ModelPack(
        name: "tiny-pack", modelType: "tiny", repository: "test/tiny-pack", revision: "main",
        files: [
            .init(name: "config.json", size: 21, sha256: "bb2dea58f91f89786107df81a9754e9bafc8434d40a580193265a7d268b51536"),
            .init(name: "weights.bin", size: 10, sha256: "84d89877f0d4041efb6bf91a16f0248f2fd573e6af05c19f96bedb9f882f7882"),
        ],
        notices: [.init(name: "NOTICE", size: 11, sha256: "b8c79c7c215773dd2d4366a4957413b4d4a5d3618598bd428339df7769e849ef")])

    static func models() -> URL {
        FileManager.default.temporaryDirectory.appending(path: "models-test-\(UUID().uuidString)")
    }

    /// Writes `text` (the published contents unless given) as the pack's file `name` in `folder`.
    static func put(_ name: String, in folder: URL, text: String? = nil) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data((text ?? contents[name]!).utf8).write(to: folder.appending(path: name))
    }
}
