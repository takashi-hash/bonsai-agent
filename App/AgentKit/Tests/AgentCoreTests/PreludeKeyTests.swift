import Foundation
import Testing
import ToolKit

@testable import AgentCore

/// A saved prelude must only start conversations with exactly the instructions and tools it was
/// computed from; otherwise the model would continue from text it was never given. A tool's
/// description counts too: ask_agent's lists the paired Macs, so pairing another one is a new prelude.
struct PreludeKeyTests {
    static func key(_ instructions: String, tools: [any AgentTool] = [EchoTool()], config: AgentConfig = AgentConfig()) -> String {
        let setup = SessionSetup(config: config, instructions: instructions, tools: tools)
        return PreludeKey(modelDirectory: URL(fileURLWithPath: "/nonexistent"), setup: setup).value
    }

    @Test func changesWithTheInstructionsAndTheToolsButNotWithSampling() {
        #expect(Self.key("A") == Self.key("A"))
        #expect(Self.key("A") != Self.key("B"))
        #expect(Self.key("A") != Self.key("A", tools: []))
        #expect(Self.key("A") != Self.key("A", tools: [EchoTool(description: "文字をそのまま返す\n- mac:Studio: ほかの Mac")]))
        #expect(Self.key("A") == Self.key("A", config: AgentConfig(temperature: 0)))
    }
}
