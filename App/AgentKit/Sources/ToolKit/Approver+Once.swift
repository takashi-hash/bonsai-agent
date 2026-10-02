extension Approver {
    /// Asks once per answer: a request the person refused earlier in the same answer (by `key`,
    /// in the answer's TurnRecord) is not asked again, and a refusal is noted for the answer, so a
    /// model cannot get the same card shown again and again, and a child's refusal reaches its
    /// parent's report. The file tools' and web tools' cards go through here too.
    public func requestApprovalOnce(_ request: ApprovalRequest, key: String) async -> Bool {
        let turn = ToolCallContext.turn
        guard turn?.remembers(key) != true else { return false }
        guard await requestApproval(request) else {
            turn?.remember(key)
            turn?.noteRefusal()
            return false
        }
        return true
    }
}
