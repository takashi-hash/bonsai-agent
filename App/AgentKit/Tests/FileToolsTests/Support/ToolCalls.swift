import FileTools
import Foundation
import ToolKit

/// Arguments as the model would pass them.
func args(_ values: [String: ToolArguments.Value]) -> ToolArguments {
    ToolArguments(values)
}

/// How work comes to run in peer mode (ToolCallContext.peerMode).
enum PeerEntry: CaseIterable, Sendable {
    /// The conversation holds the other Mac's text: a request it answers, or a reply that came before.
    case conversation
    /// The other Mac's reply came into the answer itself (ask_agent), before this call.
    case replyInAnswer
}

/// Runs `work` as a call in an answer (whose record keeps refusals) in peer mode: by default in a
/// conversation that holds the other Mac's text, as the request runner sets it up.
/// - ownFolder: the conversation's own folder (a request's `received/<short id>/`).
func inPeerMode<T>(_ entry: PeerEntry = .conversation, ownFolder: URL? = nil, _ work: () async throws -> T) async rethrows -> T {
    let turn = TurnRecord()
    if entry == .replyInAnswer { turn.noteUntrustedText(from: .otherMac) }
    return try await ToolCallContext.$conversation.withValue(ConversationScope(id: UUID(), peerMode: entry == .conversation, ownFolder: ownFolder)) {
        try await ToolCallContext.$turn.withValue(turn) { try await work() }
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
