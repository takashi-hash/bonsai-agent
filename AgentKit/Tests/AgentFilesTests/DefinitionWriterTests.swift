import Foundation
import Testing

@testable import AgentFiles

/// The writer puts a definition's file at its place in the person's folder and never over a file.
struct DefinitionWriterTests {
    @Test func putsAFileAtItsPlaceAndNeverOverOne() throws {
        let root = FileManager.default.temporaryDirectory.appending(path: "definitions-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let skill = SkillDefinition(name: "x", description: "例", tools: [], steps: "手順", file: DefinitionKind.skill.file(named: "x", in: root))

        let file = try DefinitionWriter.write(skill, into: root)

        #expect(file == root.appending(path: "Skills/x/SKILL.md"))
        #expect(try String(contentsOf: file, encoding: .utf8) == skill.fileText)
        #expect(throws: DefinitionWriter.Failure.exists("Skills/x/SKILL.md")) { try DefinitionWriter.write(skill, into: root) }
        let escaping = AgentDefinition(name: "../x", description: "例", tools: ["read_file"], skills: [], instructions: "指示", file: root)
        #expect(throws: DefinitionWriter.Failure.self) { try DefinitionWriter.write(escaping, into: root) }
    }
}
