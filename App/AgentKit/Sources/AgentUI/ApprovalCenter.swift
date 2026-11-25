public import Foundation
public import Observation
public import ToolKit

/// Holds the approvals the tools are waiting for (adding a working folder, sending a web form,
/// changing a file after untrusted text came in). Each belongs to the conversation whose work asked
/// (ToolCallContext.conversation): the chat screen shows that conversation's as cards, and
/// stopping it or leaving it for a new one declines only those. The tool that asked stays paused
/// until the person answers, or, in a conversation whose cards wait only so long (a request from
/// the other Mac, `ConversationScope.approvalTimeout`), until that time runs out.
/// What the person chose in the settings' 「確認」 tab (ApprovalMode) may let a card through without
/// asking (`asks`, the one table of mode × whether it can be undone); the conversation it belongs
/// to then shows a notice row instead (`takeNotices`), so it stays visible and can be undone.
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

    /// The person's choice, read at each request so a change counts from the next card.
    nonisolated private let mode: @Sendable () -> ApprovalMode
    /// The notices of what was approved without asking, with the conversation each belongs to,
    /// until that conversation's transcript takes them.
    @ObservationIgnored private var notices: [(conversation: UUID, text: String)] = []

    /// - mode: how the person chose to be asked; every card waits for them unless it says otherwise.
    public init(mode: @escaping @Sendable () -> ApprovalMode = { .askEachTime }) {
        self.mode = mode
    }

    /// Whether the person is asked: mode × whether what is asked about can be taken back. Anything
    /// else is approved without asking.
    nonisolated static func asks(_ reversibility: ApprovalRequest.Reversibility, in mode: ApprovalMode) -> Bool {
        switch (mode, reversibility) {
        case (.askEachTime, _): true
        case (.approveReversible, .reversible): false
        case (.approveReversible, .irreversible): true
        case (.approveEverything, _): false
        }
    }

    /// A request from outside any conversation is declined at once: no screen would show its card,
    /// nor the notice of one approved without asking.
    public nonisolated func requestApproval(_ request: ApprovalRequest) async -> Bool {
        guard let conversation = ToolCallContext.conversation else { return false }
        guard Self.asks(request.reversibility, in: mode()) else {
            await noteApprovedWithoutAsking(request, in: conversation.id)
            return true
        }
        return await withCheckedContinuation { continuation in
            Task { @MainActor in
                self.pending.append(Pending(request: request, conversation: conversation.id, continuation: continuation))
                if let timeout = conversation.approvalTimeout { self.decline(request.id, after: timeout) }
            }
        }
    }

    /// Keeps the notice of a request let through without asking, for the transcript of
    /// `conversation`: what was done, to what (not why its card would have appeared).
    private func noteApprovedWithoutAsking(_ request: ApprovalRequest, in conversation: UUID) {
        notices.append((conversation, "自動で許可: \(request.action)（\(request.target)）"))
    }

    /// What was approved without asking in `conversation` since it last took them, oldest first:
    /// its transcript shows them as notice rows after the tool rows that asked (ChatModel,
    /// IncomingRequests).
    func takeNotices(in conversation: UUID) -> [String] {
        let taken = notices.filter { $0.conversation == conversation }.map(\.text)
        notices.removeAll { $0.conversation == conversation }
        return taken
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
