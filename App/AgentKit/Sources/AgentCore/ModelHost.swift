public import Foundation
import MLXLMCommon
public import ToolKit

/// Owns the loaded model and hands out conversations. Create one per app and keep it: loading reads
/// the 8.6 GB pack and warms up the GPU (see ModelLoader), which should happen only once.
public actor ModelHost {
    public private(set) var config: AgentConfig
    private var container: ModelContainer?
    private var loading: Task<ModelContainer, Error>?
    private let preludes: PreludeStore

    public init(config: AgentConfig = AgentConfig()) {
        self.config = config
        self.preludes = PreludeStore(folder: config.preludeFolder)
    }

    /// Loads the model from `folder` from now on (the person chose another folder, or the pack was
    /// just put in place). Does nothing once a model is loaded: the next launch uses the new folder.
    public func useModel(at folder: URL) {
        guard container == nil, loading == nil else { return }
        config.modelDirectory = folder
    }

    /// Loads the model and warms it up. Safe to call many times; only the first call does work.
    public func load() async throws {
        _ = try await loadedContainer()
    }

    /// Starts a conversation that may use `tools` (checked with `ToolValidation` first), from
    /// zero or from `history` (what an earlier run of it saw; read again with the first message,
    /// about 110 tokens/s), or from `saved` (its computation written at the end of that run; only
    /// the new message is read then). The instructions and tool definitions are read by the model
    /// once and then reused by every conversation with the same ones (see Prelude); the first
    /// time takes about 14 s for the parent.
    public func makeConversation(
        tools: [any AgentTool] = [], instructions: String, history: [HistoryEntry] = [], saved: SavedCache? = nil
    ) async throws -> Conversation {
        try ToolValidation.validate(tools)
        let container = try await loadedContainer()
        let setup = SessionSetup(config: config, instructions: instructions, tools: tools)
        let start: SessionStart
        if let saved = try await SessionStart.saved(saved, for: history, setup: setup, container: container) {
            start = saved
        } else {
            let key = PreludeKey(modelDirectory: config.modelDirectory, setup: setup)
            let prelude = try await preludes.prelude(for: key) { try await PreludeBuilder.build(setup, container: container) }
            start = prelude.map(SessionStart.prelude) ?? .fresh
        }
        return Conversation(container: container, setup: setup, tools: tools, start: start, history: history)
    }

    /// How many tokens a conversation with these instructions and tools starts with (what its
    /// prelude holds), counted with the real chat template and tokenizer; the model does not run.
    /// The measure of how heavy an agent is to start.
    public func startTokens(tools: [any AgentTool], instructions: String) async throws -> Int {
        let container = try await loadedContainer()
        let setup = SessionSetup(config: config, instructions: instructions, tools: tools)
        return try await container.perform { context in
            try await PreludeBuilder.sharedStart(setup, context: context).count
        }
    }

    /// The loaded model, loading it on first use. Concurrent callers share one load.
    func loadedContainer() async throws -> ModelContainer {
        if let container { return container }
        if let loading { return try await loading.value }
        let directory = config.modelDirectory
        let task = Task { try await ModelLoader.loadAndWarmUp(directory) }
        loading = task
        defer { loading = nil }
        let loaded = try await task.value
        container = loaded
        return loaded
    }
}
