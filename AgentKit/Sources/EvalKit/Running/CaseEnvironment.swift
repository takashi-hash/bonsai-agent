import FileTools
import Foundation
import ToolKit
import WebTools

/// What one case runs in, handed to the closures that start the agent (ScenarioRunner): the
/// sandbox's files as the tools reach them, the browser its web pages are read with, the folder of
/// the definition files the scenario brought (`{definitions}/Agents/<name>.md` and the like in its
/// fixture; an absent folder when it brought none), and the stand-in person who answers the cards.
/// The agent reads that folder with the app's own definitions at every conversation start, as the
/// app reads the person's folder.
public struct CaseEnvironment: Sendable {
    public let workspace: FileWorkspace
    public let browser: WebBrowser
    public let definitions: URL
    public let approver: any Approver

    public init(workspace: FileWorkspace, browser: WebBrowser, definitions: URL, approver: any Approver) {
        self.workspace = workspace
        self.browser = browser
        self.definitions = definitions
        self.approver = approver
    }
}
