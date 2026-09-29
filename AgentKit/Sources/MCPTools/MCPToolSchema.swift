import ToolKit

/// What the model is shown of a listed tool: its input schema as parameters, and its words cut to
/// one line (they are read at the start of every conversation). An argument whose schema gives one
/// JSON type (ToolParameter.Kind; a list or `anyOf` with "null" counts as that type) is passed in
/// that type; a required argument without one makes the tool unusable (MCPError.unsupportedParameter,
/// shown in the library), an optional one is left out. The values a schema allows (`enum`) go into
/// the description. Parameters are in name order, the order the chat template writes them in.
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
            let description = oneLine(Self.description(of: property), atMost: parameterDescriptionCharacters)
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

    /// The words with the allowed values when the schema lists them: "状態（ACTIVE、INACTIVE のいずれか）".
    static func description(of property: MCPToolInfo.Property) -> String {
        guard !property.allowedValues.isEmpty else { return property.description ?? "" }
        return (property.description ?? "") + "（" + property.allowedValues.joined(separator: "、") + " のいずれか）"
    }

    /// The kinds are named as JSON Schema names the types.
    private static func kind(of type: String?) -> ToolParameter.Kind? {
        type.flatMap(ToolParameter.Kind.init(rawValue:))
    }

    /// The same rule as ToolValidation's (a parameter name that breaks it would stop the conversation).
    private static func isValidName(_ name: String) -> Bool {
        !name.isEmpty && name.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_" || $0 == "-") }
    }
}
