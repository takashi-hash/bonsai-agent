import AgentFiles
import Testing
import ToolKit

@testable import Agents

/// Reading a skill: the model chooses from the listed ones; one the person named is read too.
struct UseSkillToolTests {
    @Test func listsOnlyTheListedSkillsButReadsAnyItHas() async throws {
        let weather = SkillDefinition.stub("weather")
        let notes = SkillDefinition.stub("notes", steps: "1. 読む")
        let tool = UseSkillTool(listed: [weather], all: [weather, notes])

        #expect(tool.description.contains("- weather:"))
        #expect(!tool.description.contains("notes"))
        #expect(try await tool.call(ToolArguments(["name": .string("notes")])) == "［スキル notes の手順］\n1. 読む")
        await #expect(throws: TeamError.self) { try await tool.call(ToolArguments(["name": .string("cooking")])) }
    }

    /// Steps the person put in the message ("/name") are not read again.
    @Test func doesNotReadAgainWhatThePersonPutInTheMessage() async throws {
        let weather = SkillDefinition.stub("weather")
        let tool = UseSkillTool(listed: [weather], all: [weather])
        let turn = TurnRecord()
        turn.remember(UseSkillTool.givenKey("weather"))

        let result = try await ToolCallContext.$turn.withValue(turn) { try await tool.call(ToolArguments(["name": .string("weather")])) }

        #expect(result.contains("読み直さず"))
    }
}
