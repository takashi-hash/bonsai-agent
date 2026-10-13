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
        name: String, modelType: String, repository: String, revision: String, files: [File], notices: [File] = [],
        minimumMemory: UInt64 = 0, publisher: String = "", license: String = "", basedOn: String = ""
    ) {
        self.name = name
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

    /// Bonsai 2 27B, 2-bit with Hadamard rotation. Loading it was checked with only these six files.
    public static let bonsai2 = ModelPack(
        name: "Ternary-Bonsai-2-27B-mlx-2bit",
        modelType: "prism_hadamard_qwen35",
        repository: "prism-ml/Ternary-Bonsai-2-27B-mlx-2bit",
        revision: "fcba37d2117a7077eac6b613b2668d14d9779edd",
        files: [
            File(name: "config.json", size: 58_145, sha256: "238de7c512cc56a733421e3fd011d88f8260739e3d00e32c5d65b7943cc9f837"),
            File(name: "generation_config.json", size: 202, sha256: "e70c136c1b78ddc1fb0905bac8e733a4dc448d4f852a5dd75143fffc70be550e"),
            File(name: "chat_template.jinja", size: 8_952, sha256: "c3cf9e34abf4f9e36c2d72165aa9c132d3e2a725b6c2586aaa3a8af9d7a81041"),
            File(name: "tokenizer.json", size: 12_809_320, sha256: "0997f410c57a1f4e53b09e4be8f4a172d90edd9564368fb0847030937229b9f3"),
            File(name: "tokenizer_config.json", size: 17_928, sha256: "b11349aafa7cdc6a320767cf7ceb29ed82f7eda5d65e8e0819e76f0ce947bf27"),
            File(name: "model.safetensors", size: 8_595_477_990, sha256: "130de5925082c168b7866b2e91b52e44abbafc99017e3ca352b77b5b55a269ed"),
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
