import AgentFiles
import Foundation
import Testing

@testable import AgentUI

/// "/name" alone in the composer starts that procedure; with anything after it, or a name no
/// procedure has, the input is a message for the model.
struct SlashProcedureTests {
    @Test func theNameAloneStartsTheProcedure() {
        let procedures = [
            ProcedureDefinition(
                name: "report", description: "報告書を作る", inputs: [], steps: [.write(path: "報告.md")],
                file: URL(fileURLWithPath: "/definitions/Procedures/report.md"))
        ]
        #expect(SlashProcedure.parse("/report", procedures: procedures)?.name == "report")
        #expect(SlashProcedure.parse("/report ", procedures: procedures)?.name == "report")
        #expect(SlashProcedure.parse("/report 文", procedures: procedures) == nil)
        #expect(SlashProcedure.parse("/nothing", procedures: procedures) == nil)
    }
}
