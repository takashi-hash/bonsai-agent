/// Why ask_agent or use_skill did not run. The description goes back to the model.
enum TeamError: Error, CustomStringConvertible {
    case unknownAgent(String, known: [String])
    case unknownSkill(String, known: [String])
    /// The person refused something during this child's work earlier in the answer.
    case refusedBefore(String)
    /// The child's model called a tool the child does not have, which ended its answer: the work
    /// asked for needs that tool. `has` are the child's tools.
    case childLacksTool(String, tool: String, has: [String])
    /// The child's conversation ended with another error of its own (a call was cut off, could not
    /// be read): whose work stopped, and the error's words.
    case childStopped(String, reason: String)

    var description: String {
        switch self {
        case .unknownAgent(let name, let known):
            "\(name) というエージェントはいません。頼めるのは \(known.joined(separator: "、")) です"
        case .unknownSkill(let name, let known):
            "\(name) というスキルはありません。読めるのは \(known.joined(separator: "、")) です"
        case .refusedBefore(let name):
            "この回答の中で、\(name) の仕事でユーザーが操作を断りました。もう一度頼まず、別の方法も試さず、そのことを日本語でユーザーに伝えてください"
        case .childLacksTool(let name, let tool, let has):
            "\(name) はツール \(tool) を持っていないので、仕事が途中で止まりました（\(name) が使えるのは \(has.joined(separator: "、"))）。"
                + "\(tool) が要る部分は自分のツールで行い、\(name) には持っているツールでできることだけを頼んでください"
        case .childStopped(let name, let reason):
            "\(name) の仕事が途中で止まりました: \(reason)。同じ頼み方は繰り返さず、頼む内容を変えるか、自分のツールで行ってください"
        }
    }
}
