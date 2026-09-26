/// Why a procedure run stopped. The description is shown to the person (and goes into the model's
/// next message), so it says what to fix where it can. A step out of order is refused by the parser
/// when the definition file is read, never here.
public enum ProcedureError: Error, Equatable, CustomStringConvertible {
    /// No definition has this name.
    case unknown(String)
    /// No file matched the collect step's pattern.
    case noFiles(String)
    /// A step could not do its work; `message` is the reason as the tool or the runner wrote it.
    case stepFailed(title: String, message: String)
    /// The written file lacks these texts.
    case checkFailed(missing: [String])

    public var description: String {
        switch self {
        case .unknown(let name):
            "定型処理「\(name)」はありません"
        case .noFiles(let pattern):
            "「\(pattern)」に合うファイルがありません"
        case .stepFailed(let title, let message):
            "「\(title)」に失敗しました: \(message)"
        case .checkFailed(let missing):
            "検査に落ちました: \(missing.map { "「\($0)」" }.joined())がありません"
        }
    }
}
