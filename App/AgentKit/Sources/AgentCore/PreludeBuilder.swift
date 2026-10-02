import MLX
import MLXLMCommon

/// Builds a `Prelude`: finds the tokens every first turn starts with and runs the model over them.
enum PreludeBuilder {
    /// Shorter starts are not worth keeping: the computed state has a fixed part of about 150 MB
    /// (the model's recurrent layers), however few tokens it holds.
    static let minimumTokens = 256

    /// Nil when the start is shorter than `minimumTokens`.
    static func build(_ setup: SessionSetup, container: ModelContainer) async throws -> Prelude? {
        try await container.perform { context in
            let tokens = try await sharedStart(setup, context: context)
            guard tokens.count >= minimumTokens else { return nil }
            let cache = try context.model.newCache(parameters: setup.parameters)
            // Creating the iterator reads all the tokens and picks the next one without adding it
            // to the cache (asking for that token with `next()` would add it).
            let iterator = try TokenIterator(
                input: LMInput(tokens: MLXArray(tokens)), model: context.model, cache: cache,
                parameters: setup.parameters)
            eval(cache)
            let prelude = Prelude(tokens: tokens, cache: cache, state: iterator.state)
            return prelude.isConsistent ? prelude : nil
        }
    }

    /// The tokens two renders share when only the first message differs: the system prompt, the
    /// tool definitions and the start of the user turn.
    static func sharedStart(_ setup: SessionSetup, context: ModelContext) async throws -> [Int] {
        let first = try await tokens(of: [.user("a")], setup: setup, context: context)
        let second = try await tokens(of: [.user("b")], setup: setup, context: context)
        return zip(first, second).prefix { $0 == $1 }.map(\.0)
    }

    /// What the model reads for a turn: the instructions, the tools and `messages`, rendered by the
    /// chat template as a session renders them. The model does not run.
    static func tokens(of messages: [Chat.Message], setup: SessionSetup, context: ModelContext) async throws -> [Int] {
        let input = UserInput(
            chat: [.system(setup.instructions)] + messages, tools: setup.tools, additionalContext: setup.additionalContext)
        return try await context.processor.prepare(input: input).text.tokens.asArray(Int.self)
    }
}
