public import ToolKit

/// A tool call as the model wrote it, kept in the history: the id the chat template pairs it with
/// its result by, the tool's name and the arguments.
public struct ToolCallRecord: Codable, Sendable, Equatable {
    public let id: String?
    public let name: String
    public let arguments: [String: ToolArguments.Value]

    public init(id: String?, name: String, arguments: [String: ToolArguments.Value]) {
        self.id = id
        self.name = name
        self.arguments = arguments
    }
}
