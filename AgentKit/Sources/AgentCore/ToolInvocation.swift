public import Foundation
public import ToolKit

/// One tool call as the model made it, with how the chat shows it: the tool says that itself (its
/// label, its symbol, the argument a person cares about), so nothing here or in the chat knows
/// the tools by name.
public struct ToolInvocation: Sendable, Equatable, Identifiable {
    public let id: UUID
    public let name: String
    public let displayName: String
    /// The SF Symbol the chat shows in front of the call.
    public let symbol: String
    public let arguments: [String: ToolArguments.Value]
    /// The call in one line for a person ("memo.txt", "old.txt → archive"), or nil when it has
    /// nothing to show (see AgentTool.shownParameters).
    public let shownArgument: String?

    /// A call of `tool` with these arguments.
    public init(_ tool: any AgentTool, arguments: [String: ToolArguments.Value]) {
        self.init(
            name: tool.name, displayName: tool.displayName, symbol: tool.symbol, arguments: arguments,
            shownArgument: tool.shownArgument(in: arguments))
    }

    /// A call whose parts are given one by one: of a tool that does not exist, or one a test makes up.
    public init(
        name: String, displayName: String, symbol: String = "wrench.and.screwdriver",
        arguments: [String: ToolArguments.Value], shownArgument: String? = nil
    ) {
        self.id = UUID()
        self.name = name
        self.displayName = displayName
        self.symbol = symbol
        self.arguments = arguments
        self.shownArgument = shownArgument
    }
}
