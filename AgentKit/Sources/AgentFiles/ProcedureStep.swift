/// One step of a procedure, of a fixed kind. The app carries a step out itself; the model is asked
/// only in `askEachFile`, `combine` and `verify`, in a short conversation of its own each time, and
/// a child agent in `askAgent`.
public enum ProcedureStep: Sendable, Equatable {
    /// The kinds, named as the file names them and the screen shows them, in the order the file's
    /// error message and the form list them.
    public enum Kind: String, CaseIterable, Sendable {
        case collect = "集める"
        case askEachFile = "各ファイルに頼む"
        case combine = "まとめる"
        case askAgent = "子に頼む"
        case write = "書き出す"
        case check = "検査する"
        case verify = "確かめる"
    }

    /// 集める: the files matching `pattern` (a path with `*` in the last part, relative to the
    /// main working folder or from ~/), sorted by name, for the steps after.
    case collect(pattern: String)
    /// 各ファイルに頼む: the model reads each collected file and answers `request`; one answer per file.
    case askEachFile(request: String)
    /// まとめる: the model answers `request` over the text so far (the answers per file, a child's
    /// report, or the collected files' texts when no step made a text yet).
    case combine(request: String)
    /// 子に頼む: the child agent `name` is asked `request`, with the text so far (or the collected
    /// files' texts) after it, in a conversation of its own with its own tools; its report is the
    /// text for the steps after.
    case askAgent(name: String, request: String)
    /// 書き出す: the last text goes into this file (Word for .docx, text otherwise), at a path as
    /// the model writes paths.
    case write(path: String)
    /// 検査する: the written file must contain each of these texts.
    case check(contains: [String])
    /// 確かめる: the model is asked whether the written file (or the text so far) meets
    /// `requirement`; the run stops with the reason it gives when not.
    case verify(requirement: String)

    public var kind: Kind {
        switch self {
        case .collect: .collect
        case .askEachFile: .askEachFile
        case .combine: .combine
        case .askAgent: .askAgent
        case .write: .write
        case .check: .check
        case .verify: .verify
        }
    }

    /// The step's kind as the file names it and the screen shows it.
    public var title: String { kind.rawValue }

    /// The step's argument as written in the file.
    public var detail: String {
        switch self {
        case .collect(let pattern): pattern
        case .askEachFile(let request), .combine(let request), .verify(let request): request
        case .askAgent(let name, let request): "@\(name) \(request)"
        case .write(let path): path
        case .check(let contains): contains.map { "「\($0)」" }.joined(separator: "、")
        }
    }
}
