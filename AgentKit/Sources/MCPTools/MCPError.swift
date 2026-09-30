import ToolKit

/// Why a server's tool could not be given to an agent or could not run. What a call throws goes
/// back to the model, so it says what to do; what starting or listing throws is shown to the
/// person in the library, next to the server's file.
public enum MCPError: Error, Equatable, CustomStringConvertible {
    /// The server's process could not be started, or ended before answering `initialize`.
    case cannotStart(String)
    /// The connection ended (the server closed its output, its process ended, or it was stopped)
    /// while a request was waiting.
    case disconnected(String)
    /// No answer to the named method within the client's timeout.
    case timedOut(method: String, seconds: Int)
    /// The server answered a request with a JSON-RPC error.
    case serverError(code: Int, message: String)
    /// The server's answer is not what the method's result looks like.
    case invalidMessage(String)
    /// `tools/call` came back with `isError`; the text is the server's.
    case toolFailed(String)
    /// A required argument has no single JSON type (none, several, or a `$ref`), so the model cannot pass it.
    case unsupportedParameter(tool: String, parameter: String, type: String)
    /// An argument's name has characters a tool's argument may not have (ToolValidation).
    case invalidParameterName(tool: String, parameter: String)
    /// The person answered the card with 断る.
    case refused

    public var description: String {
        switch self {
        case .cannotStart(let reason):
            "起動できません: \(reason)"
        case .disconnected(let reason):
            "MCP のサーバーとの接続が切れました（\(reason)）。同じツールをもう一度呼ばず、そのことを日本語でユーザーに伝えてください"
        case .timedOut(let method, let seconds):
            "MCP のサーバーが \(method) に \(seconds) 秒以内に応答しませんでした。同じツールをもう一度呼ばず、そのことを日本語でユーザーに伝えてください"
        case .serverError(let code, let message):
            "MCP のサーバーがエラーを返しました（\(code)）: \(message)"
        case .invalidMessage(let detail):
            "MCP のサーバーの応答が読めません: \(detail)"
        case .toolFailed(let text):
            "ツールが失敗しました: \(text)"
        case .unsupportedParameter(let tool, let parameter, let type):
            "ツール \(tool) の引数 \(parameter) の型 \(type) は使えません（JSON の型が 1 つに決まる引数だけ）"
        case .invalidParameterName(let tool, let parameter):
            "ツール \(tool) の引数「\(parameter)」の名前は英数字・_・- だけにしてください"
        case .refused:
            "ユーザーが MCP のツールの実行を断りました。\(RefusalAdvice.text)"
        }
    }
}
