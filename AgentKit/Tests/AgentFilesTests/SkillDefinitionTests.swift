import Foundation
import Testing

@testable import AgentFiles

/// What a broken skill file is told (what a good one reads as: DefinitionFileTextTests).
struct SkillDefinitionTests {
    @Test(arguments: [
        ("---\nname: weather\ndescription: 例\n---\n", "手順（下の --- より後）がありません"),
        (
            "---\nname: weather\ndescription: 例\n---\n" + String(repeating: "長", count: DefinitionLimits.stepsCharacters + 1),
            "手順が長すぎます"
        ),
    ])
    func refusesWithTheReason(text: String, reason: String) {
        let error = #expect(throws: DefinitionError.self) {
            try SkillDefinition(reading: text, file: URL(fileURLWithPath: "/definitions/Skills/weather/SKILL.md"))
        }
        #expect(error?.message.contains(reason) == true, "\(error?.message ?? "no error")")
    }
}
