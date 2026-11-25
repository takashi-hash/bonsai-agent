import FileTools
import Foundation
import ToolKit

/// Arguments as the model would pass them.
func args(_ values: [String: ToolArguments.Value]) -> ToolArguments {
    ToolArguments(values)
}

/// Runs `work` as a call in an answer (whose record keeps refusals) of a conversation in peer mode
/// (one that holds the other Mac's text), as the request runner sets it up.
func inPeerMode<T>(_ work: () async throws -> T) async rethrows -> T {
    try await ToolCallContext.$conversation.withValue(ConversationScope(id: UUID(), peerMode: true)) {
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
