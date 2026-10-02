import Foundation
import MLXLMCommon
import ToolKit

/// What a chat session is created with, worked out once from the settings, the instructions and
/// the tools, so a conversation and its prelude are built from exactly the same values.
struct SessionSetup: @unchecked Sendable {
    let instructions: String
    let tools: [ToolSpec]?
    let parameters: GenerateParameters
    let additionalContext: [String: any Sendable]
    let today: (@Sendable () -> Date)?

    init(config: AgentConfig, instructions: String, tools: [any AgentTool]) {
        self.instructions = instructions
        self.tools = tools.isEmpty ? nil : tools.map(ToolSchema.spec(for:))
        self.parameters = GenerateParameters(
            maxTokens: config.maxTokens, temperature: config.temperature, topP: config.topP, topK: config.topK)
        self.additionalContext = ["enable_thinking": config.thinking]
        self.today = config.today
    }
}
