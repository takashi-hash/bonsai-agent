/// Why ask_agent or use_skill did not run. The description goes back to the model.
enum TeamError: Error, CustomStringConvertible {
    case unknownAgent(String, known: [String])
    case unknownSkill(String, known: [String])
    /// The person refused something during this child's work earlier in the answer.
    case refusedBefore(String)

    var description: String {
        switch self {
        case .unknownAgent(let name, let known):
            "\(name) というエージェントはいません。頼めるのは \(known.joined(separator: "、")) です"
        case .unknownSkill(let name, let known):
            "\(name) というスキルはありません。読めるのは \(known.joined(separator: "、")) です"
        case .refusedBefore(let name):
            "この回答の中で、\(name) の仕事でユーザーが操作を断りました。もう一度頼まず、別の方法も試さず、そのことを日本語でユーザーに伝えてください"
        }
    }
}
