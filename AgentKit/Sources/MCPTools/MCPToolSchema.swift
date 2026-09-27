import ToolKit

/// What the model is shown of a listed tool: its input schema as parameters, and its words cut to
/// one line (they are read at the start of every conversation). Only strings and integers can be
/// passed (ToolParameter.Kind): a required argument of another type makes the tool unusable
/// (MCPError.unsupportedParameter, shown in the library); an optional one is left out. Parameters
/// are in name order, the order the chat template writes them in.
public enum MCPToolSchema {
    static let parameterDescriptionCharacters = 80

    public static func parameters(of info: MCPToolInfo) throws -> [ToolParameter] {
        var parameters: [ToolParameter] = []
        for (name, property) in info.inputSchema.properties.sorted(by: { $0.key < $1.key }) {
            let isRequired = info.inputSchema.required.contains(name)
            guard isValidName(name) else {
                if isRequired { throw MCPError.invalidParameterName(tool: info.name, parameter: name) }
                continue
            }
            guard let kind = kind(of: property.type) else {
                if isRequired {
                    throw MCPError.unsupportedParameter(tool: info.name, parameter: name, type: property.type ?? "型なし")
                }
                continue
            }
            let description = oneLine(property.description ?? "", atMost: parameterDescriptionCharacters)
            parameters.append(isRequired ? .required(name, kind, description) : .optional(name, kind, description))
        }
        return parameters
    }

    /// The text's first line, cut.
    static func firstLine(of text: String, atMost limit: Int) -> String {
        oneLine(text.split(whereSeparator: \.isNewline).first.map(String.init) ?? "", atMost: limit)
    }

    /// Every run of whitespace (newlines included) becomes one space, and the rest is cut.
    static func oneLine(_ text: String, atMost limit: Int) -> String {
        String(text.split(whereSeparator: \.isWhitespace).joined(separator: " ").prefix(limit))
    }

    private static func kind(of type: String?) -> ToolParameter.Kind? {
        switch type {
        case "string": .string
        case "integer": .integer
        default: nil
        }
    }

    /// The same rule as ToolValidation's (a parameter name that breaks it would stop the conversation).
    private static func isValidName(_ name: String) -> Bool {
        !name.isEmpty && name.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_" || $0 == "-") }
    }
}
