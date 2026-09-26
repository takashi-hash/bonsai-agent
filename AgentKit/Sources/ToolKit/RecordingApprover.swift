/// Answers every request the same way and remembers what was asked. For tests and evals.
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
