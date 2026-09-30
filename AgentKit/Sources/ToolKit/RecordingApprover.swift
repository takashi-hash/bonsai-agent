/// Answers every request the same way and remembers what was asked. For tests, evals and the
/// tools the app only inspects (they are read, not run, so nothing is ever asked).
public actor RecordingApprover: Approver {
    public let approves: Bool
    public private(set) var requests: [ApprovalRequest] = []

    public init(approves: Bool) {
        self.approves = approves
    }

    public func requestApproval(_ request: ApprovalRequest) async -> Bool {
        requests.append(request)
        return approves
    }
}
