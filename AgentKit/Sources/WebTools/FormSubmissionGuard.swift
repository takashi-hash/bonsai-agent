import Foundation
import ToolKit
import WebKit

/// Asks the person before the agent sends a form (a POST: ordering, posting, signing in). Pages the
/// person operates themselves in the panel are not asked about, a site refused once is not asked
/// about again in the same answer, and nothing is ever downloaded.
@MainActor
final class FormSubmissionGuard {
    let approver: any Approver
    /// What the agent is doing right now (for example "ボタン「注文する」を押す"); nil when it is
    /// not acting, so the person's own clicks pass.
    private(set) var agentAction: String?
    /// The answer the agent's action belongs to, where refusals are remembered.
    private var turn: TurnRecord?
    /// Set when the person refused a submission, so the tool can report it.
    private(set) var refusedSubmission = false
    /// While true the page waits for the person's answer, so the tool keeps waiting too.
    private(set) var isAsking = false

    init(approver: any Approver) {
        self.approver = approver
    }

    func beginAgentAction(_ description: String, in turn: TurnRecord?) {
        agentAction = description
        self.turn = turn
        refusedSubmission = false
    }

    func endAgentAction() {
        agentAction = nil
        turn = nil
    }

    func decide(_ action: WebPage.NavigationAction) async -> WKNavigationActionPolicy {
        if action.shouldPerformDownload { return .cancel }
        guard let agentAction, action.navigationType == .formSubmitted,
            action.request.httpMethod?.uppercased() == "POST"
        else { return .allow }
        let site = action.request.url?.host() ?? action.request.url?.absoluteString ?? ""
        let key = "refused-form:\(site)"
        guard turn?.remembers(key) != true else {
            refusedSubmission = true
            return .cancel
        }
        let request = ApprovalRequest(action: "フォームを送信", target: site, detail: agentAction)
        isAsking = true
        defer { isAsking = false }
        guard await approver.requestApproval(request) else {
            turn?.remember(key)
            turn?.noteRefusal()
            refusedSubmission = true
            return .cancel
        }
        return .allow
    }
}
