/// Checks tool definitions before a conversation starts, so a broken definition fails at once
/// with a clear message instead of confusing the model later.
public enum ToolValidation {
    public static func validate(_ tools: [any AgentTool]) throws {
        var toolNames = Set<String>()
        for tool in tools {
            guard isValidName(tool.name) else {
                throw ToolError.invalidDefinition("ツール名「\(tool.name)」は英数字・_・- だけにしてください")
            }
            guard toolNames.insert(tool.name).inserted else {
                throw ToolError.invalidDefinition("ツール名「\(tool.name)」が重複しています")
            }
            guard !tool.description.allSatisfy(\.isWhitespace) else {
                throw ToolError.invalidDefinition("ツール「\(tool.name)」の説明が空です")
            }
            var parameterNames = Set<String>()
            for parameter in tool.parameters {
                guard isValidName(parameter.name) else {
                    throw ToolError.invalidDefinition(
                        "ツール「\(tool.name)」の引数名「\(parameter.name)」は英数字・_・- だけにしてください")
                }
                guard parameterNames.insert(parameter.name).inserted else {
                    throw ToolError.invalidDefinition(
                        "ツール「\(tool.name)」の引数名「\(parameter.name)」が重複しています")
                }
            }
        }
    }

    /// A tool's or a parameter's name: ASCII letters, digits, `_` and `-`, not empty.
    public static func isValidName(_ name: String) -> Bool {
        !name.isEmpty && name.allSatisfy(isNameCharacter)
    }

    public static func isNameCharacter(_ character: Character) -> Bool {
        character.isASCII && (character.isLetter || character.isNumber || character == "_" || character == "-")
    }
}
