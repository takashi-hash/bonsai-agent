import FileTools
import Foundation
import WebTools

/// What one case runs in, handed to the closures that start the agent (ScenarioRunner): the
/// sandbox's files as the tools reach them, the browser its web pages are read with, and the
/// folder of the definition files the scenario brought (`{definitions}/Agents/<name>.md` and the
/// like in its fixture; an absent folder when it brought none). The agent reads that folder with
/// the app's own definitions at every conversation start, as the app reads the person's folder.
public struct CaseEnvironment: Sendable {
    public let workspace: FileWorkspace
    public let browser: WebBrowser
    public let definitions: URL

    public init(workspace: FileWorkspace, browser: WebBrowser, definitions: URL) {
        self.workspace = workspace
        self.browser = browser
        self.definitions = definitions
    }
}
