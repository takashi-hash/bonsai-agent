import Foundation
import MLXLMCommon

/// What a tool call of the model's that could not be run becomes: the error the answer ends with,
/// whose words say in one line what to do about it, without the model's raw output (the library
/// keeps a preview of it, which is not for the screen).
///
/// A call naming a tool the conversation does not have is `missingTool`, whatever the library
/// called it: the library declines such a call before it looks at the name, so a well-formed call
/// to a missing tool comes back as unreadable (malformed_syntax) and nameless. It happens when an
/// agent is asked for work its tools do not cover (a child with only a glossary asked to read a
/// file); named, the person or the parent that asked the child can do that part another way.
enum ToolCallRejection {
    /// - tools: the names of the conversation's tools, in the order the model was given them.
    /// - outputLimit: the tokens one pass may write (AgentConfig.maxTokens); a call cut off there
    ///   is the usual case, a file too long to write in one go.
    static func error(_ rejection: RejectedToolCall, tools: [String], outputLimit: Int?) -> AgentError {
        let called = rejection.toolName ?? functionName(in: rejection.rawTextPreview)
        let name = called.map { "ツール \($0) " } ?? "ツール"
        let unreadable = AgentError.rejectedToolCall("\(name)の呼び出しを読み取れませんでした（\(rejection.reason.rawValue)）")
        switch rejection.reason {
        case .incompleteOutput:
            let limit = outputLimit.map { "（1 回の出力の上限 \($0.formatted()) トークン）" } ?? ""
            return .rejectedToolCall("\(name)の呼び出しが途中で切れました\(limit)。ファイルを分けて作るか、短くしてください")
        case .undeclaredTool, .malformedSyntax, .invalidArguments:
            if let called, !tools.contains(called) { return .missingTool(called, has: tools) }
            return rejection.reason == .invalidArguments
                ? .rejectedToolCall("\(name)の引数が合いません。名前と型を確かめて呼び直してください") : unreadable
        case .missingToolName, .resourceLimitExceeded:
            return unreadable
        }
    }

    /// The name in the call's `<function=name>` opening, when the text has one: the form the model
    /// writes its calls in, for which the library gives no name when it declines the call.
    private static func functionName(in text: String) -> String? {
        guard let opening = text.range(of: "<function="), let end = text[opening.upperBound...].firstIndex(of: ">") else { return nil }
        let name = text[opening.upperBound..<end]
        return name.isEmpty || name.contains(where: \.isWhitespace) ? nil : String(name)
    }
}
