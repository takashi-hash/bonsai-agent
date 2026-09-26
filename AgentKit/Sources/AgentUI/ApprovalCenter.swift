import Foundation
import Observation
import ToolKit

/// Holds the approvals the tools are waiting for (adding a working folder, sending a web form,
/// changing a file after a web page was read). The chat screen shows each one as a card; the tool
/// that asked stays paused until the person answers.
@MainActor
@Observable
public final class ApprovalCenter: Approver {
    public struct Pending: Identifiable {
        public let request: ApprovalRequest
        let continuation: CheckedContinuation<Bool, Never>
        public var id: UUID { request.id }
    }

    public private(set) var pending: [Pending] = []

    public init() {}

    public nonisolated func requestApproval(_ request: ApprovalRequest) async -> Bool {
        await withCheckedContinuation { continuation in
            Task { @MainActor in
                self.pending.append(Pending(request: request, continuation: continuation))
            }
        }
    }

    public func resolve(_ id: UUID, approved: Bool) {
        guard let index = pending.firstIndex(where: { $0.id == id }) else { return }
        pending.remove(at: index).continuation.resume(returning: approved)
    }

    /// Declines everything still waiting (for example when a new conversation starts).
    public func denyAll() {
        for item in pending { item.continuation.resume(returning: false) }
        pending.removeAll()
    }
}
