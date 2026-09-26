import AgentCore

/// The one-line description of a tool call a person sees in the chat.
enum ToolCallSummary {
    /// The argument a person cares about: "from → to", the path, the search words, the address,
    /// the agent asked, the skill read, or the element operated.
    static func argument(of call: ToolInvocation) -> String? {
        func text(_ key: String) -> String? {
            if case .string(let value)? = call.arguments[key] { value } else { nil }
        }
        if let from = text("from"), let to = text("to") { return "\(from) → \(to)" }
        return text("path") ?? text("query") ?? text("address") ?? text("agent") ?? text("name") ?? text("ref")
    }

    /// The argument and the first line of the result, for example "memo.txt → 作成しました: memo.txt".
    static func finished(_ call: ToolInvocation, result: String) -> String {
        let outcome = result.split(separator: "\n", maxSplits: 1).first.map(String.init) ?? ""
        return [argument(of: call), outcome].compactMap { $0 }.joined(separator: " → ")
    }
}
