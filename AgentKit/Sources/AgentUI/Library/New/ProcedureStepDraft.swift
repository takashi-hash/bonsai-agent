import AgentFiles
import Foundation

/// One step as the new-procedure form holds it while it is edited: its kind, picked from the
/// seven (ProcedureStep.Kind), and the words after the colon, kept when the kind changes (a
/// 子に頼む also names the child; a 検査する holds the texts to look for, separated by commas).
/// `step` is the value the file is written from.
struct ProcedureStepDraft: Identifiable {
    let id = UUID()
    var kind = ProcedureStep.Kind.collect
    /// The pattern, request, path or requirement; for a 検査する, the texts separated by commas.
    var text = ""
    /// The child a 子に頼む asks.
    var agent = ""

    var step: ProcedureStep {
        switch kind {
        case .collect: .collect(pattern: text)
        case .askEachFile: .askEachFile(request: text)
        case .combine: .combine(request: text)
        case .askAgent: .askAgent(name: agent, request: text)
        case .write: .write(path: text)
        case .check: .check(contains: texts)
        case .verify: .verify(requirement: text)
        }
    }

    /// "要点, 詳細" or "「要点」、「詳細」" → ["要点", "詳細"]: either comma, the brackets a person
    /// may add stripped (the file adds its own).
    private var texts: [String] {
        text.split(whereSeparator: { $0 == "," || $0 == "、" })
            .map { $0.trimmingCharacters(in: .whitespaces).trimmingCharacters(in: CharacterSet(charactersIn: "「」")) }
            .filter { !$0.isEmpty }
    }
}
