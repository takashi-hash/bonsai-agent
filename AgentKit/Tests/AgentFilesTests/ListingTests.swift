import AgentFiles
import Foundation
import Testing

/// Which definitions the parent's lists show: the marked ones within the limits, or the first by
/// name among the ones given (the ones the parent could list).
struct ListingTests {
    func skill(_ name: String) -> SkillDefinition {
        SkillDefinition(name: name, description: "例", tools: [], steps: "手順", file: URL(fileURLWithPath: "/definitions/Skills/\(name)/SKILL.md"))
    }

    func agent(_ name: String) -> AgentDefinition {
        AgentDefinition(name: name, description: "例", tools: ["read_file"], skills: [], instructions: "指示", file: URL(fileURLWithPath: "/definitions/Agents/\(name).md"))
    }

    func names(_ count: Int) -> [String] { (1...count).map { String(format: "s%02d", $0) } }

    @Test func untilThePersonMarksAnyTheFirstByNameAreListed() {
        let skills = names(DefinitionLimits.listedSkills + 2).map(skill).shuffled()

        let listing = Listing.byName(agents: [], skills: skills)

        #expect(listing.skills(among: skills).map(\.name) == names(DefinitionLimits.listedSkills))
        #expect(listing.agents.isEmpty)
    }

    @Test func theMarkedOnesAreListedInNameOrderWithinTheLimitAndUnknownNamesAreIgnored() {
        let skills = names(DefinitionLimits.listedSkills + 3).map(skill)

        let listing = Listing(agents: ["b", "nowhere"], skills: Set(skills.map(\.name)).union(["nowhere"]))

        #expect(listing.skills(among: skills.reversed()).map(\.name) == names(DefinitionLimits.listedSkills))
        #expect(listing.agents(among: [agent("a"), agent("b")]).map(\.name) == ["b"])
    }
}
