import MLXLMCommon
import ToolKit

/// The history as the session's own messages and back: for starting a conversation again from
/// its history, and for writing down what the session holds. The only place the two shapes meet.
enum HistoryMessages {
    static func messages(_ entries: [HistoryEntry]) -> [Chat.Message] {
        entries.map { entry in
            switch entry {
            case .user(let text):
                .user(text)
            case .assistant(let text, let calls):
                .assistant(text, toolCalls: calls.isEmpty ? nil : calls.map(toolCall))
            case .tool(let result, let call):
                .tool(result, id: call.id, name: call.name)
            }
        }
    }

    /// The session's messages as entries. The instructions are not among the session's messages,
    /// and a tool message names its call by id only, so its arguments come from the pass that
    /// made the call.
    static func entries(_ messages: [Chat.Message]) -> [HistoryEntry] {
        var calls: [String: ToolCallRecord] = [:]
        return messages.compactMap { message in
            switch message.role {
            case .user:
                return .user(message.content)
            case .assistant:
                let records = (message.tool?.toolCalls ?? []).map(record)
                for record in records { if let id = record.id { calls[id] = record } }
                return .assistant(message.content, calls: records)
            case .tool:
                let result = message.tool?.toolResult
                let call = result?.id.flatMap { calls[$0] }
                    ?? ToolCallRecord(id: result?.id, name: result?.name ?? "", arguments: [:])
                return .tool(result: message.content, call: call)
            case .system:
                return nil
            }
        }
    }

    static func toolCall(_ record: ToolCallRecord) -> ToolCall {
        ToolCall(function: .init(name: record.name, arguments: record.arguments.mapValues(json)), id: record.id)
    }

    static func json(_ value: ToolArguments.Value) -> JSONValue {
        switch value {
        case .string(let value): .string(value)
        case .integer(let value): .int(value)
        case .number(let value): .double(value)
        case .boolean(let value): .bool(value)
        case .null: .null
        case .array(let items): .array(items.map(json))
        case .object(let members): .object(members.mapValues(json))
        }
    }

    /// A call as the session holds it, as the record of it.
    private static func record(_ call: ToolCall) -> ToolCallRecord {
        ToolCallRecord(id: call.id, name: call.function.name, arguments: ToolCallArguments.decode(call.function.arguments).values)
    }
}
