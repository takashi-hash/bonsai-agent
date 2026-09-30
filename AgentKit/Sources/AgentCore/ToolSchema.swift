import MLXLMCommon
import ToolKit

/// Describes a tool to the model: the OpenAI-style function schema the chat template renders.
///
/// `required` is sorted by name. The template engine (swift-jinja) prints dictionary keys in
/// alphabetical order, both in this schema and when it re-renders a tool call into the history.
/// If the model writes the arguments in another order, the re-rendered call differs from what it
/// generated inside the assistant's message (the vendored library's message-alignment rule then
/// keeps the generated form, Vendor's local addition 5; before it the whole conversation was read
/// again). Showing one order everywhere makes the model write that order, which keeps the plain path.
enum ToolSchema {
    static func spec(for tool: any AgentTool) -> ToolSpec {
        var properties: [String: any Sendable] = [:]
        for parameter in tool.parameters {
            properties[parameter.name] =
                [
                    "type": parameter.kind.rawValue,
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
}
