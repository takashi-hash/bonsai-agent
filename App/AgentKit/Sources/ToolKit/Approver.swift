/// Asks the person before a tool does something they should decide on: changing something outside
/// the working folders (whether that folder may become a working folder, see `WorkingFolders`),
/// sending a web form, changing a file after untrusted text came into the same answer (a web page,
/// or the other Mac's text in peer mode), running a command from a definition file, and an MCP
/// server's tool that does more than read.
/// The app shows a card with allow / cancel buttons, or lets it through without asking when the
/// person chose so for its kind (`ApprovalRequest.Reversibility`); tests, evals and the tools the
/// app only inspects use `RecordingApprover`.
public protocol Approver: Sendable {
    /// Returns true when the person allows it. Waits as long as the person takes.
    func requestApproval(_ request: ApprovalRequest) async -> Bool
}
