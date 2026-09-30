import Foundation
import Testing

@testable import AgentFiles

/// The check hands a form what the file's reader would say (the readers' own tests cover the words).
struct DefinitionCheckTests {
    let file = URL(fileURLWithPath: "/definitions")

    @Test func handsAFormTheFilesReason() {
        let agent = AgentDefinition(name: "web", description: "例", tools: [], skills: [], instructions: "指示", file: file)
        let fixed = AgentDefinition(name: "web", description: "例", tools: ["read_file"], skills: [], instructions: "指示", file: file)
        #expect(DefinitionCheck.problem(in: agent) == "tools がありません")
        #expect(DefinitionCheck.problem(in: fixed) == nil)
    }
}
