/// How the parent's task is handed to a child (the other half of ChildReport): the task as the
/// parent wrote it, then the form the report must take. Fixed headings make the child compress its
/// findings itself instead of the parent losing them to a cut (ChildReport.limit is only the
/// insurance), and the parent finds the same things in the same place every time. A child the
/// person asked directly ("@name …") answers freely, so this is not used there.
enum ChildRequest {
    /// The headings of a report, in order.
    static let headings = ["結論", "根拠", "出典", "未確認"]
    /// About as long as the parent should read for one report (about a fifth of ChildReport.limit).
    static let characters = 600

    /// The message the child is sent for ask_agent's task.
    static func forChild(_ task: String) -> String {
        task + "\n［報告の形: " + headings.map { "「\($0)」" }.joined() + "の 4 つの見出しで、全体で \(characters) 字以内］"
    }
}
