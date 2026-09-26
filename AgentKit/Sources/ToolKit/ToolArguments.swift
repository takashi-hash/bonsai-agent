/// The arguments of one tool call. The typed accessors throw `ToolError` when an argument is
/// missing or has the wrong type, and that error text goes back to the model.
public struct ToolArguments: Sendable, Equatable {
    /// A value as the model wrote it. Tools read only strings and integers (see ToolParameter.Kind),
    /// but the model can write any JSON value, and traces and saved conversations keep it as it came
    /// (Codable in ToolArgumentValue+Codable.swift).
    public enum Value: Sendable, Equatable {
        case string(String)
        case integer(Int)
        case number(Double)
        case boolean(Bool)
        case null
    }

    public let values: [String: Value]

    public init(_ values: [String: Value]) {
        self.values = values
    }

    /// Whether the model passed this argument with a non-null value.
    public func contains(_ name: String) -> Bool {
        if let value = values[name], value != .null { true } else { false }
    }

    public func string(_ name: String) throws -> String {
        switch try value(name) {
        case .string(let value): return value
        default: throw ToolError.wrongType(argument: name, expected: .string)
        }
    }

    public func integer(_ name: String) throws -> Int {
        switch try value(name) {
        case .integer(let value): return value
        default: throw ToolError.wrongType(argument: name, expected: .integer)
        }
    }

    // For optional parameters: the default when the model left the argument out.

    public func string(_ name: String, default fallback: String) throws -> String {
        contains(name) ? try string(name) : fallback
    }

    public func integer(_ name: String, default fallback: Int) throws -> Int {
        contains(name) ? try integer(name) : fallback
    }

    private func value(_ name: String) throws -> Value {
        guard let value = values[name], value != .null else {
            throw ToolError.missingArgument(name)
        }
        return value
    }
}
