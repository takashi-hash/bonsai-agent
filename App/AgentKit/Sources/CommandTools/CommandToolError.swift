import ToolKit

/// Why a command tool did not run or did not succeed. The description goes back to the model.
public enum CommandToolError: Error, Equatable, CustomStringConvertible {
    /// The program the file names is not on this Mac (any more).
    case programNotFound(String)
    /// The person answered the card with 断る.
    case refused
    /// The program ended with a status other than 0; `output` is the end of what it wrote to its
    /// standard error (of its standard output when that is empty).
    case failed(status: Int32, output: String)
    case timedOut(seconds: Int)

    public var description: String {
        switch self {
        case .programNotFound(let program):
            "プログラム「\(program)」が見つかりません"
        case .refused:
            "ユーザーがコマンドの実行を断りました。\(RefusalAdvice.text)"
        case .failed(let status, let output):
            "コマンドが失敗しました（終了コード \(status)）" + (output.isEmpty ? "" : "\n\(output)")
        case .timedOut(let seconds):
            "コマンドが \(seconds) 秒たっても終わらないので止めました"
        }
    }
}
