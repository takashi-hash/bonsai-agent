/// The description of a tool that offers a list to choose from (ask_agent, use_skill): a lead
/// line, then one line per entry. It is part of what the agent reads at the start of every
/// conversation, so each line is one short description (DefinitionLimits).
enum ToolMenu {
    static func description(_ lead: String, _ entries: [(name: String, description: String)]) -> String {
        ([lead] + entries.map { "- \($0.name): \($0.description)" }).joined(separator: "\n")
    }
}
