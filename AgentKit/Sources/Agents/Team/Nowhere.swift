import FileTools
import Foundation
import ToolKit
import WebTools

/// A workspace with no working folder (so nothing can be changed) and an empty browser: for tools
/// that are read, not run (their names and parameters, the size of each agent's start). Its home
/// is the real one, so a command's "~/…" program is found as it would be in a conversation.
@MainActor
enum Nowhere {
    static func make() -> (workspace: FileWorkspace, browser: WebBrowser) {
        let nowhere = URL(fileURLWithPath: "/nonexistent")
        let approver = RecordingApprover(approves: false)
        let workspace = FileWorkspace(
            home: .homeDirectory, folders: InMemoryWorkingFolders([]), approver: approver,
            changes: FileChanges(backups: nowhere, trash: .folder(nowhere)))
        return (workspace, WebBrowser(approver: approver))
    }
}
