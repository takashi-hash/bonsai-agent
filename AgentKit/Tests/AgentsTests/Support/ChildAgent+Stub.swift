import AgentFiles
import Foundation

@testable import Agents

extension ChildAgent {
    /// A child with a name and nothing else, for tests of asking and addressing.
    static func stub(_ name: String) -> ChildAgent {
        ChildAgent(
            definition: AgentDefinition(
                name: name, description: "テスト用", tools: [], skills: [], instructions: "", file: URL(fileURLWithPath: "/definitions/Agents/\(name).md")),
            skills: [], setup: AgentSetup(name: name, instructions: "", tools: []))
    }
}
