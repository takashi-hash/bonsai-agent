public enum AgentError: Error, CustomStringConvertible {
    case modelNotFound(String)
    case busy
    case rejectedToolCall(String)
    case invalidRequest(String)

    public var description: String {
        switch self {
        case .modelNotFound(let path):
            "モデルが見つかりません: \(path)（AgentConfig.modelDirectory か環境変数 BONSAI_MODEL_DIR を確認）"
        case .busy:
            "前の回答が終わる前に次のメッセージは送れません"
        case .rejectedToolCall(let detail):
            "モデルのツール呼び出しを受け付けられませんでした: \(detail)"
        case .invalidRequest(let detail):
            detail
        }
    }
}
