/// Why a procedure run stopped. The description is shown to the person (and goes into the model's
/// next message), so it says what to fix where it can. A step out of order is refused by the parser
/// when the definition file is read, never here.
public enum ProcedureError: Error, Equatable, CustomStringConvertible {
    /// No definition has this name.
    case unknown(String)
    /// No file matched the collect step's pattern.
    case noFiles(String)
    /// A 子に頼む step names a child that is not there (its file did not load, or a tool it lists
    /// does not exist).
    case unknownAgent(String)
    /// A step could not do its work; `message` is the reason as the tool or the runner wrote it.
    case stepFailed(title: String, message: String)
    /// The written file lacks these texts.
    case checkFailed(missing: [String])
    /// The model found the result short of a 確かめる step's requirement; `reason` is its answer.
    case verifyFailed(reason: String)

    public var description: String {
        switch self {
        case .unknown(let name):
            "定型処理「\(name)」はありません"
        case .noFiles(let pattern):
            "「\(pattern)」に合うファイルがありません"
        case .unknownAgent(let name):
            "「\(name)」というエージェントはいません（ライブラリで読み込めているか確かめてください）"
        case .stepFailed(let title, let message):
            "「\(title)」に失敗しました: \(message)"
        case .checkFailed(let missing):
            "検査に落ちました: \(missing.map { "「\($0)」" }.joined())がありません"
        case .verifyFailed(let reason):
            "確かめで止まりました: \(reason)"
        }
    }
}
