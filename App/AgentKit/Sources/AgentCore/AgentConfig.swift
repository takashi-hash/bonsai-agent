public import Foundation
import AgentFiles

/// Everything that decides how the model runs. Change settings here, not at call sites.
/// What the model is told (instructions) belongs to each agent, not here.
public struct AgentConfig: Sendable {
    /// Folder of the MLX pack (config.json, tokenizer, weights).
    public var modelDirectory: URL

    /// Bonsai 2.5 can think before answering (measured on Bonsai 2, the same architecture). Off by default: output runs at about 20 tokens/s,
    /// so every 100 thinking tokens add about 5 s.
    public var thinking: Bool

    /// Upper bound on generated tokens per generation pass. A whole file written in one tool call
    /// counts (code runs at about 3 characters a token, so 8,192 is a 25 KB file); a pass cut off
    /// here loses its tool call (ToolCallRejection). A runaway pass ends after about 7 minutes
    /// at 20 tokens/s; the person can stop it before that.
    public var maxTokens: Int

    /// Sampling. Defaults are the model's own recommendation (generation_config.json).
    public var temperature: Float
    public var topP: Float
    public var topK: Int

    /// Where the computed start of conversations (see Prelude) is kept between launches, so the
    /// first conversation after a restart does not read the instructions and tools again.
    /// Nil keeps it in memory only.
    public var preludeFolder: URL?

    /// The date put in front of each message (MessageDate), or nil for none. The app gives the
    /// clock; evaluations and the benchmark leave it out so their runs stay comparable.
    public var today: (@Sendable () -> Date)?

    public init(
        modelDirectory: URL = AgentConfig.defaultModelDirectory,
        thinking: Bool = false,
        maxTokens: Int = 8192,
        temperature: Float = 1.0,
        topP: Float = 0.95,
        topK: Int = 20,
        preludeFolder: URL? = AgentConfig.standardPreludeFolder,
        today: (@Sendable () -> Date)? = nil
    ) {
        self.modelDirectory = modelDirectory
        self.thinking = thinking
        self.maxTokens = maxTokens
        self.temperature = temperature
        self.topP = topP
        self.topK = topK
        self.preludeFolder = preludeFolder
        self.today = today
    }

    /// `$BONSAI_MODEL_DIR` when set (development: the benchmark, the evals, test copies of the app),
    /// otherwise the pack's folder in the library's Models folder (docs/model-setup.md).
    public static var defaultModelDirectory: URL {
        modelDirectoryFromEnvironment
            ?? ModelPack.bonsai25.folder(in: standardModels(inLibrary: Definitions.defaultFolder(inHome: .homeDirectory)))
    }

    /// `$BONSAI_MODEL_DIR`, which comes before any other choice of model folder; nil when not set.
    public static var modelDirectoryFromEnvironment: URL? {
        guard let path = ProcessInfo.processInfo.environment["BONSAI_MODEL_DIR"], !path.isEmpty else { return nil }
        return URL(fileURLWithPath: (path as NSString).expandingTildeInPath)
    }

    /// Where the app keeps the computed starts of conversations: ~/Library/Caches/BonsaiAgent/Prelude.
    public static let standardPreludeFolder = URL.cachesDirectory.appending(path: "BonsaiAgent/Prelude", directoryHint: .isDirectory)

    /// The Models folder of a library (~/Library/Application Support/BonsaiAgent/Models for the app's own).
    public static func standardModels(inLibrary library: URL) -> URL {
        library.appending(path: "Models", directoryHint: .isDirectory)
    }
}
