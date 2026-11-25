import AgentCore
import AgentFiles
import Testing
import ToolKit

@testable import Agents

/// "@name …" goes straight to that child, "/name …" to the parent with the skill's steps in front;
/// everything else goes to the parent as it is.
struct TeamConversationTests {
    let web = ChildAgent.stub("web")
    let weather = SkillDefinition.stub("weather", steps: "1. 検索する")

    @Test func anAtMessageGoesStraightToTheChildAndTheParentHearsOfItNext() async throws {
        let parent = RecordingConversation()
        let team = TeamConversation(parent: parent, children: [web], skills: []) { _ in ScriptedChild(events: [.text("明日は雨です")]) }

        var answer = ""
        for try await event in team.send("@web 明日の横浜の天気") {
            if case .text(let piece) = event { answer += piece }
        }
        for try await _ in team.send("ありがとう") {}

        #expect(answer == "明日は雨です")
        let messages = await parent.messages
        #expect(messages.count == 1)
        #expect(messages.first?.contains("web に直接頼んだこと: 明日の横浜の天気") == true)
        #expect(messages.first?.contains("明日は雨です") == true)
        #expect(messages.first?.hasSuffix("\nありがとう") == true)
        // The child's answer may repeat a web page, so the parent's answer counts as having read one.
        #expect(await parent.sawUntrustedText == [true])
    }

    /// The chat sees the read as if the parent had asked for it, and the parent reads the steps first.
    @Test func aSlashMessagePutsTheSkillsStepsInFrontForTheParent() async throws {
        let parent = RecordingConversation()
        let team = TeamConversation(parent: parent, children: [], skills: [weather]) { _ in ScriptedChild(events: []) }
        let log = EventLog()

        for try await event in team.send("/weather 明日の横浜") { log.add(event) }

        #expect(log.all == ["started use_skill", "finished use_skill"])
        let messages = await parent.messages
        #expect(messages == ["［ユーザーが指定したスキル weather の手順］\n1. 検索する\n\n明日の横浜\n［上の手順は読み込み済み。use_skill を呼ばずに、この手順で進める］"])
        #expect(await parent.sawUntrustedText == [false])
        #expect(await parent.turns.first??.remembers(UseSkillTool.givenKey("weather")) == true)
    }

    /// The chat puts notes for the parent in front of a message (a procedure ran, a reply from
    /// another Mac over several lines); a message to a child still reaches the child, and the
    /// parent hears the notes next time.
    @Test func notesInFrontOfAnAtMessageAreKeptForTheParent() async throws {
        let parent = RecordingConversation()
        let team = TeamConversation(parent: parent, children: [web], skills: []) { _ in ScriptedChild(events: [.text("雨")]) }
        let notes = "［定型処理「report」を実行しました: 1 件を読みました］\n［Mac B から依頼の結果が届きました: 1 行目\n2 行目］"

        for try await _ in team.send(notes + "\n@web 明日の天気") {}
        for try await _ in team.send("ありがとう") {}

        let messages = await parent.messages
        #expect(messages.count == 1)
        #expect(messages.first?.hasPrefix(notes + "\n［ユーザーが web に直接頼んだこと: 明日の天気］") == true)
    }

    @Test(arguments: ["@nobody こんにちは", "/nobody こんにちは"])
    func aNameNobodyHasGoesToTheParentAsItIs(message: String) async throws {
        let parent = RecordingConversation()
        let team = TeamConversation(parent: parent, children: [web], skills: [weather]) { _ in ScriptedChild(events: []) }

        for try await _ in team.send(message) {}

        #expect(await parent.messages == [message])
        #expect(await parent.sawUntrustedText == [false])
    }
}
