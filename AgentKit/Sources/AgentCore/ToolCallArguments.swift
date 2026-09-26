import Foundation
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
        case .array, .object:
            // ToolKit has no array/object arguments yet: pass them on as JSON text.
            .string((try? JSONEncoder().encode(json)).map { String(decoding: $0, as: UTF8.self) } ?? "")
        }
    }
}
