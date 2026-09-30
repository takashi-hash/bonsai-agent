import Foundation
import MLXLMCommon

/// What the person reads when the model's tool call could not be run: one line saying what to do
/// about it, without the model's raw output (the library keeps a preview of it, which is not for
/// the screen).
enum ToolCallRejection {
    /// - outputLimit: the tokens one pass may write (AgentConfig.maxTokens); a call cut off there
    ///   is the usual case, a file too long to write in one go.
    static func message(_ rejection: RejectedToolCall, outputLimit: Int?) -> String {
        let name = rejection.toolName.map { "ツール \($0) " } ?? "ツール"
        switch rejection.reason {
        case .incompleteOutput:
            let limit = outputLimit.map { "（1 回の出力の上限 \($0.formatted()) トークン）" } ?? ""
            return "\(name)の呼び出しが途中で切れました\(limit)。ファイルを分けて作るか、短くしてください"
        case .undeclaredTool:
            return "\(name)はありません。あるツールの名前で呼び直してください"
        case .invalidArguments:
            return "\(name)の引数が合いません。名前と型を確かめて呼び直してください"
        case .malformedSyntax, .missingToolName, .resourceLimitExceeded:
            return "\(name)の呼び出しを読み取れませんでした（\(rejection.reason.rawValue)）"
        }
    }
}
