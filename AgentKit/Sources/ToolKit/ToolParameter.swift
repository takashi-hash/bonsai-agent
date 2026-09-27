/// One argument of a tool.
public struct ToolParameter: Sendable, Equatable {
    /// Only strings and integers. The chat template writes a tool call back into the history from
    /// the parsed values, and it rewrites booleans (`True`, `yes` → `true`) and numbers, so the history
    /// would no longer match what the model wrote (the vendored library's message-alignment rule keeps
    /// such a turn from being read again, but matching keeps the plain path).
    public enum Kind: String, Sendable {
        case string
        case integer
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
