/// Ends a turn that keeps calling tools: after `perTurn` calls in one answer, further calls are not
/// run and the model is told to answer with what it has. A model that cannot find something can
/// otherwise go round for minutes (seen in evals: over 100 folder listings in one answer, and a
/// parent asking its child again and again, 20 calls each time). A model that goes on calling all
/// the same is told so `patience` times; its next call ends the answer (seen in evals: 128 refused
/// calls in a row, until the run was stopped after five minutes).
///
/// An answer given inside another answer's tool call (a child agent asked by ask_agent) spends
/// that answer's calls, and may spend no more than half of those left when it starts. A child that
/// cannot do what it was asked goes on guessing with the tool it has (seen in evals: 19 glossary
/// lookups of made-up words when asked about a file it could not read); with every call gone, the
/// one who asked could not go on either, though two calls of its own would have done it.
actor ToolCallBudget {
    static let perTurn = 20
    /// The calls that are refused with words before one more ends the answer.
    static let patience = 3
    /// The budget of the answer whose tool is running.
    @TaskLocal static var current: ToolCallBudget?

    /// The budget of the answer this one is given inside, whose calls it spends.
    private let outer: ToolCallBudget?
    /// The calls this answer may make; a share is fixed at its first call.
    private var limit: Int?
    private var used = 0

    /// - outer: the budget of the answer whose tool call this answer is given in (`current`
    ///   there); nil for an answer the person asked for.
    init(inside outer: ToolCallBudget? = nil) {
        self.outer = outer
        limit = outer == nil ? Self.perTurn : nil
    }

    /// Nil while calls are left; otherwise the text that goes back instead of running the tool.
    /// - Throws: `AgentError.tooManyToolCalls` when that text was given `patience` times already.
    func spend() async throws -> String? {
        let limit = await allowed()
        used += 1
        guard used <= limit else {
            guard used <= limit + Self.patience else { throw AgentError.tooManyToolCalls(limit) }
            return outer == nil
                ? "エラー: この回答でツールを\(limit)回使いました。これ以上は使わず、ここまでで分かったことをユーザーに伝えてください"
                : "エラー: この仕事でツールを\(limit)回使いました。これ以上は使わず、ここまでで分かったことを報告してください"
        }
        return try await outer?.spend()
    }

    /// The calls this answer may make: a share takes half of what is left outside, at least one.
    private func allowed() async -> Int {
        if let limit { return limit }
        let share = max(1, (await outer?.left() ?? Self.perTurn) / 2)
        limit = share
        return share
    }

    private func left() async -> Int {
        max(0, await allowed() - used)
    }
}
