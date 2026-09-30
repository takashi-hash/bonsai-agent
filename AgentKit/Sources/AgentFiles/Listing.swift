import Foundation

/// Which of the definitions the parent's two lists show: the agents `ask_agent` offers and the
/// skills `use_skill` offers, read at the start of every conversation. The person marks them, at
/// most `DefinitionLimits.listedAgents` and `listedSkills`, so the start stays light and the choice
/// easy; until they mark any, the first by name among the ones that can be listed are (`byName`:
/// Team gives it the children that fit and the skills the parent can use). The rest stay loaded:
/// the person calls them by name ("@name", "/name"), and a tool call by name finds them too.
public struct Listing: Sendable, Equatable {
    public var agents: Set<String>
    public var skills: Set<String>

    public init(agents: Set<String> = [], skills: Set<String> = []) {
        self.agents = agents
        self.skills = skills
    }

    /// The first by name among these, as many as the lists hold: what is listed until the person
    /// marks any. Only what the parent could list is given, so nothing else takes a place.
    public static func byName(agents: [AgentDefinition], skills: [SkillDefinition]) -> Listing {
        Listing(
            agents: Set(Self.first(DefinitionLimits.listedAgents, of: agents, \.name).map(\.name)),
            skills: Set(Self.first(DefinitionLimits.listedSkills, of: skills, \.name).map(\.name)))
    }

    /// The listed ones among `candidates`, in name order and within the limit; a marked name that
    /// is not among them is ignored.
    public func agents(among candidates: [AgentDefinition]) -> [AgentDefinition] {
        Self.first(DefinitionLimits.listedAgents, of: candidates.filter { agents.contains($0.name) }, \.name)
    }

    public func skills(among candidates: [SkillDefinition]) -> [SkillDefinition] {
        Self.first(DefinitionLimits.listedSkills, of: candidates.filter { skills.contains($0.name) }, \.name)
    }

    private static func first<T>(_ limit: Int, of items: [T], _ name: KeyPath<T, String>) -> [T] {
        Array(items.sorted { $0[keyPath: name] < $1[keyPath: name] }.prefix(limit))
    }
}
