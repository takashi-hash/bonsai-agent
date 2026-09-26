/// One step of a procedure, of a fixed kind. The app carries a step out itself; the model is asked
/// only in `askEachFile` and `combine`, in a short conversation of its own each time.
public enum ProcedureStep: Sendable, Equatable {
    /// 集める: the files matching `pattern` (a path with `*` in the last part, relative to the
    /// main working folder or from ~/), sorted by name, for the steps after.
    case collect(pattern: String)
    /// 各ファイルに頼む: the model reads each collected file and answers `request`; one answer per file.
    case askEachFile(request: String)
    /// まとめる: the model answers `request` over the answers so far (the collected files' texts
    /// when no step asked about each file).
    case combine(request: String)
    /// 書き出す: the last text goes into this file (Word for .docx, text otherwise), at a path as
    /// the model writes paths.
    case write(path: String)
    /// 検査する: the written file must contain each of these texts.
    case check(contains: [String])

    /// The step's kind as the file names it and the screen shows it.
    public var title: String {
        switch self {
        case .collect: "集める"
        case .askEachFile: "各ファイルに頼む"
        case .combine: "まとめる"
        case .write: "書き出す"
        case .check: "検査する"
        }
    }

    /// The step's argument as written in the file.
    public var detail: String {
        switch self {
        case .collect(let pattern): pattern
        case .askEachFile(let request), .combine(let request): request
        case .write(let path): path
        case .check(let contains): contains.map { "「\($0)」" }.joined(separator: "、")
        }
    }
}
