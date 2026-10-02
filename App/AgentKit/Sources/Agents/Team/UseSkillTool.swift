import AgentCore
import AgentFiles
import ToolKit

/// Reads a skill's steps into the conversation as this tool's result, for the agent to follow.
/// Only the listed skills are in the description (the model chooses from them); a skill the person
/// named is read too. The steps are read when needed, so the start of the conversation (and its
/// saved computation) stays the same. Steps the person put in front of the message ("/name") are
/// not read again: the model asked for them anyway in the evals, so the answer is one short line.
struct UseSkillTool: AgentTool {
    /// What the model chooses from: one line each in the description.
    let listed: [SkillDefinition]
    /// Every skill this agent may read.
    let all: [SkillDefinition]

    static let toolName = "use_skill"
    static let toolDisplayName = "スキルを読む"
    static let toolSymbol = "book"

    var name: String { Self.toolName }
    var displayName: String { Self.toolDisplayName }
    var symbol: String { Self.toolSymbol }
    var description: String {
        ToolMenu.description(
            "決まった仕事の手順（スキル）を読む。次のどれかに当てはまる仕事のときだけ、始める前に読む（メッセージに手順が付いているときは読まない）:",
            listed.map { ($0.name, $0.description) })
    }
    let parameters: [ToolParameter] = [
        .required("name", .string, "スキルの名前")
    ]

    func call(_ arguments: ToolArguments) async throws -> String {
        let name = try arguments.string("name")
        guard let skill = all.first(where: { $0.name == name }) else {
            throw TeamError.unknownSkill(name, known: listed.map(\.name))
        }
        if ToolCallContext.turn?.remembers(Self.givenKey(skill.name)) == true {
            return "［スキル \(skill.name) の手順はユーザーのメッセージに付いています。読み直さず、その手順で進めてください］"
        }
        return Self.steps(of: skill)
    }

    /// What the answer's record remembers when the person put this skill's steps in the message.
    static func givenKey(_ name: String) -> String {
        "skill-given:\(name)"
    }

    /// The steps as the model reads them.
    static func steps(of skill: SkillDefinition) -> String {
        "［スキル \(skill.name) の手順］\n\(skill.steps)"
    }

    /// The call as the chat shows it when the person named the skill ("/name …") instead of the model.
    static func invocation(_ skill: SkillDefinition) -> ToolInvocation {
        ToolInvocation(
            name: toolName, displayName: toolDisplayName, symbol: toolSymbol, arguments: ["name": .string(skill.name)],
            shownArgument: skill.name)
    }
}
