import Foundation
import Testing

@testable import AgentFiles

/// What a broken agent file is told (what a good one reads as: DefinitionFileTextTests).
struct AgentDefinitionTests {
    @Test(arguments: [
        ("---\nname: web\ndescription: 例\ntools: read_file\nskill: weather\n---\n指示", "skill という項目はありません"),
        ("---\nname: web\ndescription: 例\n---\n指示", "tools がありません"),
        (TestFolder.agent("web", body: ""), "指示文（下の --- より後）がありません"),
        (TestFolder.agent("web", body: String(repeating: "長", count: DefinitionLimits.instructionsCharacters + 1)), "指示文が長すぎます"),
    ])
    func refusesWithTheReason(text: String, reason: String) {
        let error = #expect(throws: DefinitionError.self) {
            try AgentDefinition(reading: text, file: URL(fileURLWithPath: "/definitions/Agents/web.md"))
        }
        #expect(error?.message.contains(reason) == true, "\(error?.message ?? "no error")")
    }
}
