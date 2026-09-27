/// How the parent's task is handed to a child (the other half of ChildReport): the task as the
/// parent wrote it, then the form the report must take. Fixed headings make the child compress its
/// findings itself instead of the parent losing them to a cut (ChildReport.limit is only the
/// insurance), and the parent finds the same things in the same place every time. A child that can
/// create files is told to put a long result in a file under 作業メモ/ and report its gist and
/// path, so the parent (and the person) get the whole of it without it passing through the parent's
/// context. A child the person asked directly ("@name …") answers freely, so this is not used there.
enum ChildRequest {
    /// The headings of a report, in order.
    static let headings = ["結論", "根拠", "出典", "未確認"]
    /// About as long as the parent should read for one report (about a fifth of ChildReport.limit).
    static let characters = 600
    /// Where a child puts a long result, inside the main working folder.
    static let notesFolder = "作業メモ"

    /// The message the child is sent for ask_agent's task.
    /// - writesFiles: whether the child can create files (has create_file).
    static func forChild(_ task: String, writesFiles: Bool) -> String {
        let form = "報告の形: " + headings.map { "「\($0)」" }.joined() + "の 4 つの見出しで、全体で \(characters) 字以内"
        let files = "。報告に収まらない長い成果物（表・一覧・本文の写し）だけを create_file で \(notesFolder)/内容が分かる名前.md に書き、"
            + "「\(headings[0])」にその要点とパスを書く。短い答えはファイルにしない"
        return task + "\n［" + form + (writesFiles ? files : "") + "］"
    }
}
