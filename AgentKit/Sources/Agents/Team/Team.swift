import AgentFiles
import ToolKit

/// The child agents and skills from the definition files, checked against the tools that exist:
/// which children can be asked, with which tools and skills, which skills the parent can use, and
/// which of them the parent's two lists show (Listing). A definition that does not fit is left out
/// and reported like a problem in its file.
public struct Team: Sendable {
    /// Every child that fits; "@name" reaches any of them.
    public let children: [ChildAgent]
    /// The children `ask_agent` lists.
    public let listedChildren: [ChildAgent]
    /// Every skill whose tools exist.
    public let skills: [SkillDefinition]
    /// The skills whose tools the parent has; "/name" reaches any of them.
    public let parentSkills: [SkillDefinition]
    /// The skills `use_skill` lists for the parent.
    public let listedSkills: [SkillDefinition]
    /// Which of them the parent's lists show: the person's marks, or, until they mark any, the
    /// first by name among the children that fit and the skills the parent can use (what the
    /// parent could not list takes no place).
    public let listing: Listing
    /// The files that were not loaded, the definitions left out before this check, then the
    /// definitions that did not fit.
    public let problems: [DefinitionProblem]
    /// The names a child may be given in its `tools`, in the order the tools were given.
    public let toolNames: [String]

    /// - listing: the person's marks for the parent's lists; nil until they mark any.
    /// - tools: every tool a child may be given.
    /// - parentTools: the names of the parent's own tools.
    /// - problems: definitions left out before this check (a tool whose program is not on this
    ///   Mac), reported with the others.
    public init(
        _ definitions: Definitions, listing: Listing?, tools: [any AgentTool], parentTools: [String],
        problems: [DefinitionProblem] = []
    ) {
        var seen: Set<String> = []
        toolNames = tools.map(\.name).filter { seen.insert($0).inserted }
        let tools = Dictionary(tools.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })
        var problems = definitions.problems + problems
        var skills: [SkillDefinition] = []
        for skill in definitions.skills {
            let unknown = skill.tools.filter { tools[$0] == nil }
            if unknown.isEmpty {
                skills.append(skill)
            } else {
                problems.append(DefinitionProblem(file: skill.file, message: Self.unknownTools(unknown, known: tools)))
            }
        }
        var children: [ChildAgent] = []
        for agent in definitions.agents {
            do {
                children.append(try Self.child(agent, tools: tools, skills: skills))
            } catch {
                problems.append(error)
            }
        }
        let parentSkills = skills.filter { $0.toolsMissing(from: parentTools).isEmpty }
        let listing = listing ?? Listing.byName(agents: children.map(\.definition), skills: parentSkills)
        let listedNames = Set(listing.agents(among: children.map(\.definition)).map(\.name))
        self.children = children
        self.listedChildren = children.filter { listedNames.contains($0.name) }
        self.skills = skills
        self.parentSkills = parentSkills
        self.listedSkills = listing.skills(among: parentSkills)
        self.listing = listing
        self.problems = problems
    }

    private static func child(
        _ agent: AgentDefinition, tools: [String: any AgentTool], skills: [SkillDefinition]
    ) throws(DefinitionProblem) -> ChildAgent {
        func problem(_ message: String) -> DefinitionProblem {
            DefinitionProblem(file: agent.file, message: message)
        }
        let unknown = agent.tools.filter { tools[$0] == nil }
        guard unknown.isEmpty else { throw problem(unknownTools(unknown, known: tools)) }
        var usable: [SkillDefinition] = []
        for name in agent.skills {
            guard let skill = skills.first(where: { $0.name == name }) else {
                throw problem("\(name) というスキルはありません")
            }
            let missing = skill.toolsMissing(from: agent.tools)
            guard missing.isEmpty else {
                throw problem("スキル \(name) が使う \(missing.joined(separator: "、")) が tools にありません")
            }
            usable.append(skill)
        }
        let own = agent.tools.compactMap { tools[$0] }
        let setup = AgentSetup(
            name: agent.name, instructions: agent.instructions,
            tools: own + (usable.isEmpty ? [] : [UseSkillTool(listed: usable, all: usable)]))
        return ChildAgent(definition: agent, skills: usable, setup: setup)
    }

    private static func unknownTools(_ names: [String], known: [String: any AgentTool]) -> String {
        "\(names.joined(separator: "、")) というツールはありません（使えるのは \(known.keys.sorted().joined(separator: "、"))）"
    }
}
