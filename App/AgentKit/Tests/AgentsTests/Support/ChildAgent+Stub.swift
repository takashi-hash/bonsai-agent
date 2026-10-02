import AgentFiles
import Foundation
import ToolKit

@testable import Agents

extension ChildAgent {
    /// A child with a name (and the given tools) and nothing else, for tests of asking and addressing.
    static func stub(_ name: String, tools: [any AgentTool] = []) -> ChildAgent {
        ChildAgent(
            definition: AgentDefinition(
                name: name, description: "テスト用", tools: tools.map(\.name), skills: [], instructions: "",
                file: URL(fileURLWithPath: "/definitions/Agents/\(name).md")),
            skills: [], setup: AgentSetup(name: name, instructions: "", tools: tools))
    }
}
