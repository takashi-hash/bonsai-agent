import AgentFiles
import Foundation
import Testing
import ToolKit

@testable import Agents

/// How the definition files are checked against the tools that exist.
struct TeamTests {
    let tools: [any AgentTool] = ["read_file", "search_web", "open_page"].map(NamedTool.init)

    func web(tools: [String], skills: [String] = []) -> AgentDefinition {
        AgentDefinition(
            name: "web", description: "ウェブ", tools: tools, skills: skills, instructions: "指示",
            file: URL(fileURLWithPath: "/definitions/Agents/web.md"))
    }

    func skill(_ name: String, tools: [String]) -> SkillDefinition {
        SkillDefinition(
            name: name, description: "例", tools: tools, steps: "手順",
            file: URL(fileURLWithPath: "/definitions/Skills/\(name)/SKILL.md"))
    }

    @Test func aChildGetsItsToolsAndSkillsAndTheParentTheSkillsItCanUse() {
        let definitions = Definitions(
            agents: [web(tools: ["search_web", "open_page"], skills: ["weather"])],
            skills: [skill("weather", tools: ["search_web"]), skill("notes", tools: ["read_file"])])

        let team = Team(definitions, listing: .byName(of: definitions), tools: tools, parentTools: ["read_file"])

        #expect(team.problems.isEmpty)
        #expect(team.children.map(\.name) == ["web"])
        #expect(team.listedChildren.map(\.name) == ["web"])
        #expect(team.children[0].setup.tools.map(\.name) == ["search_web", "open_page", "use_skill"])
        #expect(team.children[0].skills.map(\.name) == ["weather"])
        #expect(team.skills.map(\.name) == ["weather", "notes"])
        #expect(team.parentSkills.map(\.name) == ["notes"])
        #expect(team.listedSkills.map(\.name) == ["notes"])
    }

    /// The parent's lists show the marked ones; the others stay there to be called by name.
    @Test func theParentListsTheMarkedSkillsAndKeepsTheOthers() {
        let definitions = Definitions(skills: [skill("notes", tools: ["read_file"]), skill("weather", tools: ["search_web"])])

        let team = Team(definitions, listing: Listing(skills: ["weather"]), tools: tools, parentTools: ["read_file", "search_web"])

        #expect(team.parentSkills.map(\.name) == ["notes", "weather"])
        #expect(team.listedSkills.map(\.name) == ["weather"])
    }

    @Test(arguments: [
        (["search_web", "fly"], [String](), "fly というツールはありません"),
        (["search_web"], ["cooking"], "cooking というスキルはありません"),
        (["open_page"], ["weather"], "スキル weather が使う search_web が tools にありません"),
    ])
    func aChildWhoseToolsOrSkillsDoNotFitIsLeftOut(tools: [String], skills: [String], reason: String) {
        let definitions = Definitions(agents: [web(tools: tools, skills: skills)], skills: [skill("weather", tools: ["search_web"])])

        let team = Team(definitions, listing: .byName(of: definitions), tools: self.tools, parentTools: [])

        #expect(team.children.isEmpty)
        #expect(team.problems.count == 1)
        #expect(team.problems.first?.message.contains(reason) == true, "\(team.problems)")
    }
}
