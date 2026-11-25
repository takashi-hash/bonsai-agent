import AgentCore
import Foundation
import ToolKit

/// The person's conversation in a case, held as the app's chat holds it (ChatModel): the
/// conversation the person's turns go to; its id, which the cards of its answers belong to; whether
/// it is in peer mode (from the first text from another Mac on); and the notes the model is told in
/// front of the next message (MessageNotes), which a procedure leaves for the message after it.
struct PersonChat {
    private var conversation: any AgentConversation
    private let id = UUID()
    private var peerMode = false
    private var notes: [String] = []

    init(_ conversation: any AgentConversation) {
        self.conversation = conversation
    }

    /// A result came in from a request the person sent: the model hears every note of it, in the
    /// app's order and words (AskingNote), with the next message.
    mutating func hear(_ result: PeerResult) {
        notes += AskingNote.inOrder(
            to: result.from, task: result.task, ending: .result(reply: result.reply, files: result.files ?? []))
        heardFromAnotherMac()
    }

    /// Notes the model hears with the next message (how a request the agent sent ended, after its
    /// wait was over).
    mutating func hear(_ notes: [String]) {
        self.notes += notes
    }

    /// The other Mac's text came into the conversation: it is in peer mode from now on, as its
    /// record makes it in the app.
    mutating func heardFromAnotherMac() {
        peerMode = true
    }

    /// Carries the conversation over into a new one (summary and restart, as the app does when a
    /// conversation grows long), in peer mode if it is.
    /// - Returns: the note the new one starts from (the summary).
    mutating func carryOver(
        by handover: (_ old: any AgentConversation, _ peerMode: Bool) async throws -> any AgentConversation
    ) async throws -> String? {
        conversation = try await handover(conversation, peerMode)
        return await conversation.history().first.flatMap { if case .user(let text) = $0 { text } else { nil } }
    }

    /// Sends the person's message with the notes in front of it, in the conversation's scope.
    mutating func send(_ text: String, timeout: Double) async -> TurnTrace {
        let message = MessageNotes.message(text, after: notes)
        notes = []
        let conversation = conversation
        return await ToolCallContext.$conversation.withValue(scope) {
            await TurnRecorder.record(conversation, user: message, timeout: timeout)
        }
    }

    /// Runs a procedure in place of a message, in the conversation's scope: nothing goes to the
    /// conversation, so the notes wait for the next message.
    /// - label: what the trace shows as the person's message ("/report").
    func run(
        procedure name: String, label: String, timeout: Double, _ run: @escaping @Sendable () async throws -> ProcedureResult
    ) async -> TurnTrace {
        await ToolCallContext.$conversation.withValue(scope) {
            await TurnRecorder.record(procedure: name, user: label, timeout: timeout, run: run)
        }
    }

    private var scope: ConversationScope {
        ConversationScope(id: id, peerMode: peerMode)
    }
}
