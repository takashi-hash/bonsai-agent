import AgentCore

/// The one-line description of a tool call a person sees in the chat.
enum ToolCallSummary {
    /// The argument and the first line of the result, for example "memo.txt → 作成しました: memo.txt";
    /// just the argument when the result is empty.
    static func finished(_ call: ToolInvocation, result: String) -> String {
        let outcome = result.split(separator: "\n", maxSplits: 1).first.map(String.init)
        return [call.shownArgument, outcome].compactMap { $0 }.joined(separator: " → ")
    }
}
