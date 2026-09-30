import AgentFiles
import Foundation

/// Reads "/name" typed alone in the composer as the person starting that procedure with its
/// default inputs. Only the name, nothing after it: "/name text" is a skill's steps sent along
/// with a message, which goes to the model as before.
enum SlashProcedure {
    static func parse(_ input: String, procedures: [ProcedureDefinition]) -> ProcedureDefinition? {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.hasPrefix("/") else { return nil }
        let name = text.dropFirst()
        return procedures.first { $0.name == name }
    }
}
