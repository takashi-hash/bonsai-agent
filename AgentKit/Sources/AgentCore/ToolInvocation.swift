public import Foundation
public import ToolKit

/// One tool call as the model made it.
public struct ToolInvocation: Sendable, Equatable, Identifiable {
    public let id: UUID
    public let name: String
    public let displayName: String
    /// The SF Symbol the chat shows in front of the call.
    public let symbol: String
    public let arguments: [String: ToolArguments.Value]

    public init(
        name: String, displayName: String, symbol: String = "wrench.and.screwdriver",
        arguments: [String: ToolArguments.Value]
    ) {
        self.id = UUID()
        self.name = name
        self.displayName = displayName
        self.symbol = symbol
        self.arguments = arguments
    }
}
