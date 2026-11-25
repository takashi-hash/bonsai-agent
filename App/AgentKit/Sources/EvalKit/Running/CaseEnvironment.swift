import FileTools
import Foundation
import ToolKit
import WebTools

/// What one case runs in, handed to the closures that start the agent (ScenarioRunner): the
/// sandbox's files as the tools reach them, the browser its web pages are read with, the folder of
/// the definition files the scenario brought (`{definitions}/Agents/<name>.md` and the like in its
/// fixture; an absent folder when it brought none), the stand-in person who answers the cards, and
/// the scenario's scripted Macs. The agent reads that folder with the app's own definitions at every
/// conversation start, as the app reads the person's folder.
public struct CaseEnvironment: Sendable {
    public let workspace: FileWorkspace
    public let browser: WebBrowser
    public let definitions: URL
    public let approver: any Approver
    /// The paired Macs the person's conversations may ask (Scenario.macs), as the app hands its
    /// chat's conversations AgentAsking; nil when the scenario declares none. A conversation that
    /// answers another Mac's request never gets them (requests do not chain).
    public let macs: (any MacAsking)?

    public init(workspace: FileWorkspace, browser: WebBrowser, definitions: URL, approver: any Approver, macs: (any MacAsking)? = nil) {
        self.workspace = workspace
        self.browser = browser
        self.definitions = definitions
        self.approver = approver
        self.macs = macs
    }
}
