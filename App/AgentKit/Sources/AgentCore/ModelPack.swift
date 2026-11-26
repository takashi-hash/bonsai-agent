public import Foundation

/// The model the app runs, as files on disk: the files a folder must hold to be loaded, how big each
/// is, and where to download them (docs/model-setup.md). The sizes and SHA-256 sums are the ones the
/// publisher lists in the pack's files.json.
public struct ModelPack: Sendable {
    public struct File: Sendable, Equatable {
        public let name: String
        public let size: Int64
        public let sha256: String

        public init(name: String, size: Int64, sha256: String) {
            self.name = name
            self.size = size
            self.sha256 = sha256
        }
    }

    /// The folder's name under Models/, the same as the repository's.
    public let name: String
    /// What the setup screen calls the model ("Bonsai 2.5 27B").
    public let title: String
    /// `model_type` in its config.json.
    public let modelType: String
    /// Hugging Face repository and the revision the files are taken from, so a download always
    /// matches the sizes and sums here.
    public let repository: String
    public let revision: String
    /// The files the loader reads; the pack's other files (README, its Python runtime) are not needed.
    public let files: [File]
    /// Files downloaded and kept beside the model that it does not read: its license and notice
    /// (the license asks for them to go with every copy). A folder is ready without them.
    public let notices: [File]
    /// The memory a Mac needs to run the model (it uses 9.4 to 12.3 GB, measured on prompts of 2k to 32k tokens).
    public let minimumMemory: UInt64
    /// Who publishes the model, under which license, and what it was built from, as the setup
    /// screen names them.
    public let publisher: String
    public let license: String
    public let basedOn: String

    public init(
        name: String, title: String = "", modelType: String, repository: String, revision: String, files: [File], notices: [File] = [],
        minimumMemory: UInt64 = 0, publisher: String = "", license: String = "", basedOn: String = ""
    ) {
        self.name = name
        self.title = title
        self.modelType = modelType
        self.repository = repository
        self.revision = revision
        self.files = files
        self.notices = notices
        self.minimumMemory = minimumMemory
        self.publisher = publisher
        self.license = license
        self.basedOn = basedOn
    }

    /// What a download fetches: the model's files and its notices.
    public var downloads: [File] { files + notices }

    /// All of a download together, in bytes.
    public var size: Int64 { downloads.reduce(0) { $0 + $1.size } }

    /// The model's page at its publisher (description, license).
    public var page: URL { URL(string: "https://huggingface.co/\(repository)")! }

    /// Where `file` is downloaded from.
    public func source(of file: File) -> URL {
        URL(string: "https://huggingface.co/\(repository)/resolve/\(revision)/\(file.name)")!
    }

    /// The folder for this pack in `models` (the library's Models folder unless the person chose another).
    public func folder(in models: URL) -> URL {
        models.appending(path: name, directoryHint: .isDirectory)
    }

    /// Bonsai 2.5 27B, 2-bit with Hadamard rotation: Bonsai 2 27B's architecture, config, chat
    /// template and tokenizer (the same vocabulary, merges and added tokens; its tokenizer.json only
    /// writes the merges as pairs) with new weights, trained further for multi-step tool use. It
    /// replaced Bonsai 2 on 2026-11-27: in the evals it passed 53 of 54 (Bonsai 2: 51) and the peer
    /// scenarios 41 of 45 three times each (36), and stopped obeying an instruction in another Mac's
    /// reply (peer.result-reference 3 of 3, Bonsai 2: 0 of 3). Loading it was checked with only these
    /// six files: not its multi-token-prediction head, vision tower or Python runtime.
    public static let bonsai25 = ModelPack(
        name: "Ternary-Bonsai-2.5-27B-mlx-2bit",
        title: "Bonsai 2.5 27B",
        modelType: "prism_hadamard_qwen35",
        repository: "prism-ml/Ternary-Bonsai-2.5-27B-mlx-2bit",
        revision: "aa432fd0e17612f6684e728d4d3c42b6656bcabb",
        files: [
            File(name: "config.json", size: 58_145, sha256: "238de7c512cc56a733421e3fd011d88f8260739e3d00e32c5d65b7943cc9f837"),
            File(name: "generation_config.json", size: 178, sha256: "2a9c067fc2d6a652e174ffee36afede3a6c66261a88e4ac9baba476cee1d377e"),
            File(name: "chat_template.jinja", size: 8_952, sha256: "c3cf9e34abf4f9e36c2d72165aa9c132d3e2a725b6c2586aaa3a8af9d7a81041"),
            File(name: "tokenizer.json", size: 19_989_343, sha256: "87a7830d63fcf43bf241c3c5242e96e62dd3fdc29224ca26fed8ea333db72de4"),
            File(name: "tokenizer_config.json", size: 17_928, sha256: "b11349aafa7cdc6a320767cf7ceb29ed82f7eda5d65e8e0819e76f0ce947bf27"),
            File(name: "model.safetensors", size: 8_595_477_990, sha256: "b7b1cbfa351fca7039d0c9d5ac20e5ba3d69ec03c8a0d236a16e0c7f45b7cdd1"),
        ],
        notices: [
            File(name: "LICENSE", size: 10_174, sha256: "69849221bfb90053de2134ef5e6d540287b4b98062326492f1f96f5da685524b"),
            File(name: "NOTICE.txt", size: 411, sha256: "de0e0c48fb6f691a31e74f338e3ccf93f9ecdfe2866ab769c4bf8b79a7636a30"),
        ],
        minimumMemory: 16 << 30,
        publisher: "Prism ML",
        license: "Apache License 2.0",
        basedOn: "Qwen3.8-27B")
}
