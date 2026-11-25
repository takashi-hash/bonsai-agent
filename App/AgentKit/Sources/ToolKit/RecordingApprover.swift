import Foundation

/// Answers every request the same way and remembers what was asked, with the conversation it was
/// asked in (ToolCallContext.conversation, which is how the app's cards are filed). For tests,
/// evals and the tools the app only inspects (they are read, not run, so nothing is ever asked).
public actor RecordingApprover: Approver {
    public let approves: Bool
    public private(set) var requests: [ApprovalRequest] = []
    /// One for each of `requests` (the conversation's id); nil for one asked outside any conversation.
    public private(set) var conversations: [UUID?] = []

    public init(approves: Bool) {
        self.approves = approves
    }

    public func requestApproval(_ request: ApprovalRequest) async -> Bool {
        requests.append(request)
        conversations.append(ToolCallContext.conversation?.id)
        return approves
    }
}
