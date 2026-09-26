import AgentFiles
import Foundation

extension SkillDefinition {
    /// A skill with a name and steps and nothing else, for tests of reading and addressing.
    static func stub(_ name: String, steps: String = "手順") -> SkillDefinition {
        SkillDefinition(
            name: name, description: "テスト用", tools: [], steps: steps,
            file: URL(fileURLWithPath: "/definitions/Skills/\(name)/SKILL.md"))
    }
}
