import Foundation

/// Reads a definition's file text the way its file would be read, and says what is wrong with it:
/// the ライブラリ window's forms show this before they write the file. What needs the other
/// definitions and the tools (an unknown tool, a skill's tools the agent lacks) is found at the
/// next load, as for a file written by hand.
public enum DefinitionCheck {
    /// The reason the definition could not be used, in words for the person, or nil when it can.
    public static func problem(in definition: some DefinitionFile) -> String? {
        let kind = type(of: definition).kind
        let text = definition.fileText
        let file = kind.file(named: "new", in: URL(fileURLWithPath: "/"))
        do {
            switch kind {
            case .agent: _ = try AgentDefinition(reading: text, file: file)
            case .skill: _ = try SkillDefinition(reading: text, file: file)
            case .procedure: _ = try ProcedureDefinition(reading: text, file: file)
            case .tool: _ = try ToolDefinition(reading: text, file: file)
            case .server: _ = try ServerDefinition(reading: text, file: file)
            }
            return nil
        } catch {
            return "\(error)"
        }
    }
}
