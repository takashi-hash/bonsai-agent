import AgentFiles

/// A completion the composer offers while the person types a name after "@" (an agent) or "/" (a
/// skill the parent can read, then a procedure) at the start of the input. "/name" does nothing
/// for a skill only children can read (it is reached through "@child"), so none is offered.
struct Suggestion: Identifiable, Equatable, Sendable {
    /// "@web", "/weather"
    let text: String
    let description: String
    var id: String { text }

    /// The completions for what is typed so far; none once a space follows the name.
    static func matching(
        _ input: String, agents: [AgentDirectory.Agent], skills: [AgentDirectory.Skill], procedures: [ProcedureDefinition]
    ) -> [Suggestion] {
        guard let mark = input.first, mark == "@" || mark == "/", !input.contains(where: \.isWhitespace) else { return [] }
        let typed = input.dropFirst()
        if mark == "@" {
            return agents.filter { $0.name.hasPrefix(typed) }.map { Suggestion(text: "@\($0.name)", description: $0.definition.description) }
        }
        return skills.filter { $0.readableByParent && $0.name.hasPrefix(typed) }
            .map { Suggestion(text: "/\($0.name)", description: $0.definition.description) }
            + procedures.filter { $0.name.hasPrefix(typed) }.map { Suggestion(text: "/\($0.name)", description: $0.description) }
    }
}
