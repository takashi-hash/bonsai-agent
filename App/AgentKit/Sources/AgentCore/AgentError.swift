public import Foundation

public enum AgentError: Error, CustomStringConvertible {
    /// The model's folder does not hold a pack the app can load (docs/model-setup.md).
    case modelNotReady(ModelPackStatus, folder: URL)
    case busy
    case rejectedToolCall(String)
    /// The model called a tool the conversation does not have, which ends the answer; `has` are
    /// the names of the tools it does have, in the order the model was given them.
    case missingTool(String, has: [String])
    /// The model went on calling tools after it was told, more than once, that the answer's calls
    /// (this many) were used up, which ends the answer.
    case tooManyToolCalls(Int)
    case invalidRequest(String)

    public var description: String {
        switch self {
        case .modelNotReady(let status, let folder):
            "モデルを読み込めません: \(status.summary)（\(folder.path)。置き場所は docs/model-setup.md）"
        case .busy:
            "前の回答が終わる前に次のメッセージは送れません"
        case .rejectedToolCall(let detail):
            detail
        case .missingTool(let name, let has):
            "持っていないツール \(name) を呼ぼうとしました。"
                + (has.isEmpty ? "この会話にツールはありません" : "使えるのは \(has.joined(separator: "、")) です")
        case .tooManyToolCalls(let limit):
            "ツールを使える回数（\(limit) 回）を使い切ったあとも呼び続けたので、回答を止めました"
        case .invalidRequest(let detail):
            detail
        }
    }
}
