import AgentCore
import Agents
import ToolKit

/// One agent's start: how many tokens its conversation starts with, and the most it may (StartBudget).
struct StartTokens {
    let name: String
    let tokens: Int
    let limit: Int

    /// The Mac the parent's start is measured with, as ask_agent lists one: a common name, two words.
    static let sampleMac = AskableMac(id: "sample", handle: MacHandle.handles(for: ["MacBook Air"])[0], name: "MacBook Air")

    /// Measured with the real template and tokenizer (see ModelHost.startTokens): the parent, the
    /// parent with one paired Mac (its handle in ask_agent's menu and the menu's shared last line;
    /// under the parent's budget too), then the children.
    /// - setups: every agent, the parent first (Assistant.setupsForInspection).
    /// - parentWithMac: the parent with `sampleMac` paired (Assistant.parentForInspection).
    static func measure(_ setups: [AgentSetup], parentWithMac: AgentSetup, host: ModelHost) async throws -> [StartTokens] {
        let named = [(setups[0], name: setups[0].name), (parentWithMac, name: "\(parentWithMac.name)（Mac 1 台）")]
            + setups.dropFirst().map { ($0, name: $0.name) }
        var starts: [StartTokens] = []
        for (index, (setup, name)) in named.enumerated() {
            let tokens = try await host.startTokens(tools: setup.tools, instructions: setup.instructions)
            starts.append(StartTokens(name: name, tokens: tokens, limit: StartBudget.tokens(isParent: index < 2)))
        }
        return starts
    }
}
