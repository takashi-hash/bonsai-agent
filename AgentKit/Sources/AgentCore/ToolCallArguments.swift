import MLXLMCommon
import ToolKit

/// Turns the arguments the model wrote (as MLXLMCommon parsed them) into ToolKit's `ToolArguments`.
enum ToolCallArguments {
    static func decode(_ json: [String: JSONValue]) -> ToolArguments {
        ToolArguments(json.mapValues(value(from:)))
    }

    static func value(from json: JSONValue) -> ToolArguments.Value {
        switch json {
        case .null: .null
        case .bool(let value): .boolean(value)
        case .int(let value): .integer(value)
        case .double(let value): .number(value)
        case .string(let value): .string(value)
        case .array(let items): .array(items.map(value(from:)))
        case .object(let members): .object(members.mapValues(value(from:)))
        }
    }
}
