/// Asks the person before a tool does something they should decide on: changing something outside
/// the working folders (whether that folder may become a working folder, see `WorkingFolders`),
/// sending a web form, changing an existing file after a web page was read in the same answer,
/// running a command from a definition file, and an MCP server's tool that does more than read.
/// The app shows a card with allow / cancel buttons; tests, evals and the tools the app only
/// inspects use `RecordingApprover`.
public protocol Approver: Sendable {
    /// Returns true when the person allows it. Waits as long as the person takes.
    func requestApproval(_ request: ApprovalRequest) async -> Bool
}
