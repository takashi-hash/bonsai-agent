import Foundation
import Observation
import ToolKit

/// Holds the approvals the tools are waiting for (adding a working folder, sending a web form,
/// changing a file after untrusted text came in). Each belongs to the conversation whose work asked
/// (ToolCallContext.conversation): the chat screen shows that conversation's as cards, and
/// stopping it or leaving it for a new one declines only those. The tool that asked stays paused
/// until the person answers, or, in a conversation whose cards wait only so long (a request from
/// the other Mac, `ConversationScope.approvalTimeout`), until that time runs out.
@MainActor
@Observable
public final class ApprovalCenter: Approver {
    public struct Pending: Identifiable {
        public let request: ApprovalRequest
        /// The conversation whose work asked.
        let conversation: UUID
        let continuation: CheckedContinuation<Bool, Never>
        public var id: UUID { request.id }
    }

    public private(set) var pending: [Pending] = []

    public init() {}

    /// A request from outside any conversation is declined at once: no screen would show its card.
    public nonisolated func requestApproval(_ request: ApprovalRequest) async -> Bool {
        guard let conversation = ToolCallContext.conversation else { return false }
        return await withCheckedContinuation { continuation in
            Task { @MainActor in
                self.pending.append(Pending(request: request, conversation: conversation.id, continuation: continuation))
                if let timeout = conversation.approvalTimeout { self.decline(request.id, after: timeout) }
            }
        }
    }

    /// Declines the card once `timeout` has passed, as if the person had refused: the tool hears
    /// no (and notes the refusal as for any), and the card leaves. One answered before is gone, so
    /// nothing happens then.
    private func decline(_ id: UUID, after timeout: Duration) {
        Task {
            try? await Task.sleep(for: timeout)
            resolve(id, approved: false)
        }
    }

    /// What the work of `conversation` is waiting for, in the order it asked.
    func pending(in conversation: UUID) -> [Pending] {
        pending.filter { $0.conversation == conversation }
    }

    public func resolve(_ id: UUID, approved: Bool) {
        guard let index = pending.firstIndex(where: { $0.id == id }) else { return }
        pending.remove(at: index).continuation.resume(returning: approved)
    }

    /// Declines everything the work of `conversation` is still waiting for (its answer was
    /// stopped, or a new conversation took its place); other conversations' cards stay.
    func denyAll(in conversation: UUID) {
        for item in pending(in: conversation) {
            resolve(item.id, approved: false)
        }
    }
}
