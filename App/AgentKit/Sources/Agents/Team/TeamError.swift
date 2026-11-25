import ToolKit

/// Why ask_agent or use_skill did not run. The description goes back to the model.
enum TeamError: Error, CustomStringConvertible {
    /// `known`: the listed agents, then the Macs that can be asked now.
    case unknownAgent(String, known: [String])
    case unknownSkill(String, known: [String])
    /// The person refused something during this child's work earlier in the answer.
    case refusedBefore(String)
    /// The child's model called a tool the child does not have, which ended its answer. `has` are
    /// the child's tools. The name it called may be one nobody has (web_search, shell), so the
    /// parent is told to use its own tools, not that tool (told 「web_search が要る部分は自分で」, it
    /// called web_search itself, which ended its own answer).
    case childLacksTool(String, tool: String, has: [String])
    /// The child's conversation ended with another error of its own (a call was cut off, could not
    /// be read): whose work stopped, and the error's words.
    case childStopped(String, reason: String)
    /// The person refused, on its card, that the Mac with this handle be asked; it is not asked
    /// about again in this answer.
    case macRefused(String)
    /// A request to the Mac with this handle ended without a result earlier in this answer; it is
    /// not asked again in this answer.
    case macEndedBefore(String)

    var description: String {
        switch self {
        case .unknownAgent(let name, let known):
            "\(name) というエージェントはいません。頼めるのは \(known.joined(separator: "、")) です"
        case .unknownSkill(let name, let known):
            "\(name) というスキルはありません。読めるのは \(known.joined(separator: "、")) です"
        case .refusedBefore(let name):
            "この回答の中で、\(name) の仕事でユーザーが操作を断りました。もう一度頼まず、別の方法も試さず、そのことを日本語でユーザーに伝えてください"
        case .childLacksTool(let name, let tool, let has):
            "\(name) は、自分にないツール（\(tool)）を使おうとして途中で止まりました。\(name) が使えるのは \(has.joined(separator: "、")) だけです。"
                + "それでできない部分は自分の持っているツールで行い、\(name) には、それでできることだけを頼んでください"
        case .childStopped(let name, let reason):
            "\(name) の仕事が途中で止まりました: \(reason)。同じ頼み方は繰り返さず、頼む内容を変えるか、自分のツールで行ってください"
        case .macRefused(let handle):
            "ユーザーが \(handle) に頼むことを許可しなかったので、頼んでいません。\(RefusalAdvice.text)"
        case .macEndedBefore(let handle):
            "この回答の中で \(handle) への依頼は結果なしで終わっています。もう一度頼まず、そのことを日本語でユーザーに伝えてください"
        }
    }
}
