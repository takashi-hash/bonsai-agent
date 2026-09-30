import AgentCore
import Agents

/// One agent's start: how many tokens its conversation starts with, and the most it may (StartBudget).
struct StartTokens {
    let name: String
    let tokens: Int
    let limit: Int

    /// Measured with the real template and tokenizer (see ModelHost.startTokens).
    /// - setups: every agent, the parent first (Assistant.setupsForInspection).
    static func measure(_ setups: [AgentSetup], host: ModelHost) async throws -> [StartTokens] {
        var starts: [StartTokens] = []
        for (index, setup) in setups.enumerated() {
            let tokens = try await host.startTokens(tools: setup.tools, instructions: setup.instructions)
            starts.append(StartTokens(name: setup.name, tokens: tokens, limit: StartBudget.tokens(isParent: index == 0)))
        }
        return starts
    }
}
