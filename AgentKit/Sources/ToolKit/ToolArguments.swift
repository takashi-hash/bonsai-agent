import Foundation

/// The arguments of one tool call. The typed accessors throw `ToolError` when an argument is
/// missing or has the wrong type, and that error text goes back to the model.
public struct ToolArguments: Sendable, Equatable {
    /// A value as the model wrote it: any JSON value. Traces and saved conversations keep it as it
    /// came (Codable in ToolArgumentValue+Codable.swift); cards and checks read it as one line
    /// (ToolArgumentValue+Text.swift).
    public enum Value: Sendable, Equatable {
        case string(String)
        case integer(Int)
        case number(Double)
        case boolean(Bool)
        case null
        case array([Value])
        case object([String: Value])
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

    /// A number; an integer counts.
    public func number(_ name: String) throws -> Double {
        switch try value(name) {
        case .number(let value): return value
        case .integer(let value): return Double(value)
        default: throw ToolError.wrongType(argument: name, expected: .number)
        }
    }

    /// A boolean; the words "true" and "false" count (a model may write them as text).
    public func boolean(_ name: String) throws -> Bool {
        switch try value(name) {
        case .boolean(let value): return value
        case .string(let text) where text.lowercased() == "true": return true
        case .string(let text) where text.lowercased() == "false": return false
        default: throw ToolError.wrongType(argument: name, expected: .boolean)
        }
    }

    /// An object; a text that is a JSON object counts.
    public func object(_ name: String) throws -> [String: Value] {
        if case .object(let members) = try parsed(name) { return members }
        throw ToolError.wrongType(argument: name, expected: .object)
    }

    /// An array; a text that is a JSON array counts.
    public func array(_ name: String) throws -> [Value] {
        if case .array(let items) = try parsed(name) { return items }
        throw ToolError.wrongType(argument: name, expected: .array)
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

    /// The value, with a text that is JSON read as that JSON (an object or array the model wrote as text).
    private func parsed(_ name: String) throws -> Value {
        let value = try value(name)
        guard case .string(let text) = value, let json = try? JSONDecoder().decode(Value.self, from: Data(text.utf8)) else {
            return value
        }
        return json
    }
}
