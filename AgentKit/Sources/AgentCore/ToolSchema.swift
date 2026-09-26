import MLXLMCommon
import ToolKit

/// Describes a tool to the model: the OpenAI-style function schema the chat template renders.
///
/// `required` is sorted by name. The template engine (swift-jinja) prints dictionary keys in
/// alphabetical order, both in this schema and when it re-renders a tool call into the history.
/// If the model writes the arguments in another order, the re-rendered history no longer matches
/// what it generated, and this model's KV cache cannot rewind, so the whole conversation is read
/// again (15 s or more). Showing one order everywhere makes the model write that order.
enum ToolSchema {
    static func spec(for tool: any AgentTool) -> ToolSpec {
        var properties: [String: any Sendable] = [:]
        for parameter in tool.parameters {
            properties[parameter.name] =
                [
                    "type": jsonType(of: parameter.kind),
                    "description": parameter.description,
                ] as [String: any Sendable]
        }
        return [
            "type": "function",
            "function": [
                "name": tool.name,
                "description": tool.description,
                "parameters": [
                    "type": "object",
                    "properties": properties,
                    "required": tool.parameters.filter(\.isRequired).map(\.name).sorted(),
                ] as [String: any Sendable],
            ] as [String: any Sendable],
        ]
    }

    // MLXLMCommon has its own `ToolParameter`; this file sees both modules, so name ours in full.
    static func jsonType(of kind: ToolKit.ToolParameter.Kind) -> String {
        switch kind {
        case .string: "string"
        case .integer: "integer"
        }
    }
}
