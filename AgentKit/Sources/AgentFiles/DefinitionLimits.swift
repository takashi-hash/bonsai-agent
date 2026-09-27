/// How big the parts people write may be. Each one ends up in what the model reads (about 110
/// tokens/s), so these keep agents light; a file over a limit is not loaded (see docs/agents-and-skills.md).
public enum DefinitionLimits {
    public static let nameCharacters = 32
    /// One line of the parent's list, read at the start of every conversation.
    public static let descriptionCharacters = 60
    /// A child's instructions, read at the start of its conversation.
    public static let instructionsCharacters = 400
    /// A skill's steps, read into the conversation each time the skill is used.
    public static let stepsCharacters = 1_500
    /// Lines in the parent's two lists (Listing); how many definitions there are is not limited.
    public static let listedAgents = 6
    public static let listedSkills = 10

    /// Lowercase ASCII letters, digits and `-` (not first or last): it is typed after `@` and
    /// passed as a tool argument.
    static func checkName(_ name: String) throws {
        let allowed = name.allSatisfy { $0.isASCII && ($0.isLowercase || $0.isNumber || $0 == "-") }
        guard allowed, !name.hasPrefix("-"), !name.hasSuffix("-"), name.count <= nameCharacters else {
            throw DefinitionError("name「\(name)」は英小文字・数字・- で \(nameCharacters) 文字までにしてください")
        }
    }

    static func check(_ text: String, _ label: String, atMost limit: Int) throws {
        guard text.count <= limit else {
            throw DefinitionError("\(label)が長すぎます（\(text.count) 文字。\(limit) 文字まで）")
        }
    }
}
