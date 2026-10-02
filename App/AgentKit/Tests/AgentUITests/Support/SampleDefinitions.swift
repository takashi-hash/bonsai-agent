import AgentFiles
import Foundation

@testable import AgentUI

/// Definitions a test can make by name, as the library shows them.
enum SampleDefinitions {
    static func agent(_ name: String, tools: [String] = []) -> AgentDirectory.Agent {
        AgentDirectory.Agent(
            definition: AgentDefinition(
                name: name, description: "テスト用", tools: tools, skills: [], instructions: "",
                file: URL(fileURLWithPath: "/definitions/Agents/\(name).md")),
            skills: [])
    }

    static func skill(_ name: String, description: String = "テスト用", readableByParent: Bool = true) -> AgentDirectory.Skill {
        AgentDirectory.Skill(
            definition: SkillDefinition(
                name: name, description: description, tools: [], steps: "手順", file: URL(fileURLWithPath: "/definitions/Skills/\(name)/SKILL.md")),
            readers: [], readableByParent: readableByParent)
    }

    static func procedure(_ name: String) -> ProcedureDefinition {
        ProcedureDefinition(
            name: name, description: "報告書を作る", inputs: [ProcedureInput(key: "folder", defaultValue: "reports")],
            steps: [.collect(pattern: "{folder}/*.md")], file: URL(fileURLWithPath: "/definitions/Procedures/\(name).md"))
    }

    static func tool(_ name: String, description: String) -> ToolDefinition {
        ToolDefinition(
            name: name, description: description, command: ["/usr/bin/\(name)", "{path}"],
            parameters: [ToolDefinition.Parameter(name: "path", description: "パス")], confirms: true, timeout: 30,
            file: URL(fileURLWithPath: "/definitions/Tools/\(name).md"))
    }

    static func server(_ name: String, description: String, tools: [String] = []) -> AgentDirectory.Server {
        AgentDirectory.Server(
            definition: ServerDefinition(
                name: name, description: description, command: ["/usr/bin/\(name)"], confirms: true,
                file: URL(fileURLWithPath: "/definitions/MCP/\(name).md")),
            tools: tools)
    }
}
