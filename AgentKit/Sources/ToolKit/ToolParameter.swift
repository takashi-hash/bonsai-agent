/// One argument of a tool.
public struct ToolParameter: Sendable, Equatable {
    /// The argument's JSON Schema type, the word the model is shown. Our own tools use strings and
    /// integers, the simplest for the model to write; a server's tool (MCP) declares what its schema
    /// says. The vendored library reads what the model wrote in the declared type (`"true"` → a
    /// boolean, a JSON text → an object), and its message-alignment rule keeps the model's own
    /// spelling in the history when the template would write the value back differently.
    public enum Kind: String, Sendable {
        case string
        case integer
        case number
        case boolean
        case object
        case array
    }

    public let name: String
    public let kind: Kind
    public let description: String
    public let isRequired: Bool

    public static func required(_ name: String, _ kind: Kind, _ description: String) -> ToolParameter {
        ToolParameter(name: name, kind: kind, description: description, isRequired: true)
    }

    public static func optional(_ name: String, _ kind: Kind, _ description: String) -> ToolParameter {
        ToolParameter(name: name, kind: kind, description: description, isRequired: false)
    }
}
