/// Ends a turn that keeps calling tools: after `perTurn` calls in one answer, further calls are not
/// run and the model is told to answer with what it has. A model that cannot find something can
/// otherwise go round for minutes (seen in evals: over 100 folder listings in one answer, and a
/// parent asking its child again and again, 20 calls each time). The calls of a child agent count
/// toward the answer it runs in (see ToolRunner).
actor ToolCallBudget {
    static let perTurn = 20
    /// The budget of the answer whose tool is running.
    @TaskLocal static var current: ToolCallBudget?
    private var used = 0

    /// Nil while calls are left; otherwise the text that goes back instead of running the tool.
    func spend() -> String? {
        used += 1
        guard used > Self.perTurn else { return nil }
        return "エラー: この回答でツールを\(Self.perTurn)回使いました。これ以上は使わず、ここまでで分かったことをユーザーに伝えてください"
    }
}
