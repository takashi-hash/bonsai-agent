import Foundation
import MLXLMCommon

/// What a session's computation starts from: nothing, the prelude every conversation with these
/// instructions and tools shares, or a saved cache of this very conversation with the tokens it holds.
enum SessionStart {
    case fresh
    case prelude(Prelude)
    case saved(PromptCacheSnapshot, tokens: [Int])

    /// The saved cache of `conversation`, when the file is there, belongs to it and holds the start
    /// of what the model reads today for `history` with `setup`; nil otherwise (the conversation
    /// then starts from the prelude and reads its history again).
    static func saved(
        _ cache: SavedCache?, for history: [HistoryEntry], setup: SessionSetup, container: ModelContainer
    ) async throws -> SessionStart? {
        guard let cache, FileManager.default.fileExists(atPath: cache.file.path),
            let snapshot = try? loadPromptCacheSnapshot(url: cache.file),
            snapshot.metadata["conversation"] == cache.conversation,
            let tokens = snapshot.metadata["tokens"]?.split(separator: ",").compactMap({ Int($0) }), !tokens.isEmpty
        else { return nil }
        // The instructions, the tools (their listing) or the history may have changed since the
        // cache was written. The session would then drop the cache and read everything again:
        // Bonsai 2's recurrent layers cannot be cut back to the part that still matches.
        let today = try await container.perform { context in
            try await PreludeBuilder.tokens(of: HistoryMessages.messages(history) + [.user("a")], setup: setup, context: context)
        }
        return today.starts(with: tokens) ? .saved(snapshot, tokens: tokens) : nil
    }
}
