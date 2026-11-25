public import AgentCore
import Foundation
import PeerLink
import ToolKit

/// Runs one request from another Mac with the model, in the background: the parent assistant in a
/// conversation of its own (`start`, made the way the chat makes one, from an empty history),
/// given the request as one message (RequestNote). The run has the model from the start of its
/// conversation to the end of its answer (ModelQueue): the chat's answer waits meanwhile
/// (順番待ち), and nothing inside the run waits for the model again. Its work is in peer mode with
/// cards that wait 10 minutes and the request's `received/<short id>/` as its own folder, where
/// adding and rewriting files is not asked about (ConversationScope), and all under one call id, so
/// its changes are listed and taken back together (FileChanges).
public struct RequestRunner: Sendable {
    /// Starts the conversation a request runs in.
    public typealias Start = @Sendable () async throws -> any AgentConversation

    /// How long a card of the run waits for the person before it counts as refused: nobody may be
    /// watching the Mac that answers.
    static let cardTimeout: Duration = .seconds(600)

    private let queue: ModelQueue
    private let start: Start

    /// - queue: where the run waits for the model (`ModelHost.queue`).
    public init(queue: ModelQueue, start: @escaping Start) {
        self.queue = queue
        self.start = start
    }

    /// Runs `message` to its answer.
    /// - conversation: the request conversation; the run's cards belong to it.
    /// - callID: what the run's changes are recorded under.
    /// - folder: the request's own folder, `received/<short id>/` in the main working folder.
    /// - progress: where the run stands: `submitted` while it waits for the model, `working` once
    ///   it has it.
    /// - event: the answer's events, for the transcript.
    /// - Throws: CancellationError when stopped (also while it waits); what the start or the model throws.
    @MainActor
    func run(
        _ message: String, conversation: UUID, callID: UUID, folder: URL, progress: (PeerMessage.TaskState) -> Void,
        event: (AgentEvent) -> Void
    ) async throws {
        let scope = ConversationScope(id: conversation, peerMode: true, approvalTimeout: Self.cardTimeout, ownFolder: folder)
        try await ToolCallContext.$conversation.withValue(scope) {
            try await ToolCallContext.$callID.withValue(callID) {
                try await queue.run(waiting: { progress(.submitted) }) {
                    progress(.working)
                    let conversation = try await start()
                    for try await answerEvent in conversation.send(message) { event(answerEvent) }
                    // A stopped answer just ends its stream.
                    try Task.checkCancellation()
                }
            }
        }
    }
}
