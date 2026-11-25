import FileTools
import Foundation
import ToolKit

/// Arguments as the model would pass them.
func args(_ values: [String: ToolArguments.Value]) -> ToolArguments {
    ToolArguments(values)
}

/// Runs `work` as a call in an answer (whose record keeps refusals) in peer mode, in a conversation
/// that holds the other Mac's text, as the request runner sets it up. (The other way into peer mode,
/// a reply that came into the answer, is the same mode: ToolCallContextTests.)
/// - ownFolder: the conversation's own folder (a request's `received/<short id>/`).
func inPeerMode<T>(ownFolder: URL? = nil, _ work: () async throws -> T) async rethrows -> T {
    try await ToolCallContext.$conversation.withValue(ConversationScope(id: UUID(), peerMode: true, ownFolder: ownFolder)) {
        try await ToolCallContext.$turn.withValue(TurnRecord()) { try await work() }
    }
}

/// The FileToolError the work throws, or nil when it succeeds.
func fileError<T>(_ work: () async throws -> T) async -> FileToolError? {
    do {
        _ = try await work()
        return nil
    } catch let error as FileToolError {
        return error
    } catch {
        return nil
    }
}
