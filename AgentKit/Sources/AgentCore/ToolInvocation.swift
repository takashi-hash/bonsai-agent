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

    /// The argument a person cares about, for a one-line account of the call: "from → to", the
    /// path, the search words, the address, the agent asked, the skill read, or the element
    /// operated; nil when the call has none of those.
    public var shownArgument: String? {
        func text(_ key: String) -> String? {
            if case .string(let value)? = arguments[key] { value } else { nil }
        }
        if let from = text("from"), let to = text("to") { return "\(from) → \(to)" }
        return text("path") ?? text("query") ?? text("address") ?? text("agent") ?? text("name") ?? text("ref")
    }
}
