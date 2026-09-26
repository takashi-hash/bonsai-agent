import AgentCore
import Foundation
import Testing

@testable import AgentUI

/// The screen's state: starting, sending, errors, starting over, moving between conversations.
@MainActor
struct ChatModelTests {
    @Test func sendsAndShowsTheAnswer() async throws {
        let model = ChatModel { _ in ScriptedConversation(events: SampleEvents.answerWithTool) }
        await model.begin()
        #expect(model.status == .ready)
        model.input = "memo.txt を作って"
        await model.send()?.value
        #expect(model.messages.map(\.kind) == [.user, .tool(running: false), .assistant])
        #expect(!model.isAnswering)
        #expect(model.input.isEmpty)
    }

    @Test func putsAnAddressInFrontOfTheInputOnce() {
        let model = ChatModel { _ in ScriptedConversation(events: []) }
        model.input = "明日の天気"
        model.insertAddress("@web")
        model.insertAddress("@web")
        #expect(model.input == "@web 明日の天気")
        model.input = ""
        model.insertAddress("/weather")
        #expect(model.input == "/weather ")
    }

    /// After each answer the model's context size is kept (and saved); past the limit the
    /// conversation is summed up and started over from the summary, with a note on screen.
    @Test func keepsTheContextSizeAndCarriesOverPastTheLimit() async throws {
        let started = StartedHistories()
        let stats = TurnStats(seconds: 1, passes: [PassStats(cachedPromptTokens: 1_800, newPromptTokens: 200, generatedTokens: 50)])
        let summary: [HistoryEntry] = [.user("［要約］前の話"), .assistant("続きをどうぞ。", calls: [])]
        let model = ChatModel(compaction: Compaction(limit: 2_050, compactor: ScriptedCompactor(result: summary))) { record in
            await started.add(record.history)
            return ScriptedConversation(events: [.text("答え"), .finished(stats)], entries: [.user("質問"), .assistant("答え", calls: [])])
        }
        await model.begin()
        model.input = "質問"
        await model.send()?.value
        #expect(model.contextTokens == 2_050)
        #expect(model.conversations.current.contextTokens == 2_050)

        await model.compacting?.value
        #expect(!model.isCompacting)
        #expect(model.contextTokens == nil)
        #expect(model.conversations.current.history == summary)
        #expect(await started.all == [[], summary])
        #expect(model.messages.map(\.kind) == [.user, .assistant, .notice(isError: false)])
        #expect(model.messages.last?.text.contains("整理") == true)
    }

    @Test func droppedPathsFollowTheTextSeparatedBySpaces() {
        let model = ChatModel { _ in ScriptedConversation(events: []) }
        model.insertPaths(["memo.txt"])
        #expect(model.input == "memo.txt ")
        model.input = "この2つを比べて"
        model.insertPaths(["~/Desktop/a.txt", "notes/会議 資料.txt"])
        #expect(model.input == "この2つを比べて ~/Desktop/a.txt \"notes/会議 資料.txt\" ")
        model.insertPaths([])
        #expect(model.input == "この2つを比べて ~/Desktop/a.txt \"notes/会議 資料.txt\" ")
    }

    @Test func errorsBecomeANotice() async throws {
        let model = ChatModel { _ in ScriptedConversation(events: [.text("途中")], failure: .busy) }
        await model.begin()
        model.input = "こんにちは"
        await model.send()?.value
        #expect(model.messages.last?.kind == .notice(isError: true))
        #expect(model.messages.last?.text.contains("前の回答が終わる前") == true)
        #expect(!model.isAnswering)
    }

    @Test func cannotSendBeforeTheModelIsReadyOrWithEmptyInput() async throws {
        let model = ChatModel { _ in ScriptedConversation() }
        model.input = "こんにちは"
        #expect(!model.canSend)
        #expect(model.send() == nil)
        await model.begin()
        model.input = "   "
        #expect(!model.canSend)
        model.input = "こんにちは"
        #expect(model.canSend)
    }

    @Test func aFailedStartIsShown() async throws {
        let model = ChatModel { _ in throw AgentError.modelNotFound("/nowhere") }
        await model.begin()
        guard case .failed(let message) = model.status else {
            Issue.record("expected failed, got \(model.status)")
            return
        }
        #expect(message.contains("/nowhere"))
    }

    @Test func newConversationClearsAndStartsAgain() async throws {
        let starts = StartCounter()
        let model = ChatModel { _ in
            await starts.next()
            return ScriptedConversation(events: [.text("はい"), .finished(TurnStats(seconds: 0.5, passes: []))])
        }
        await model.begin()
        model.input = "こんにちは"
        await model.send()?.value
        #expect(!model.messages.isEmpty)
        await model.newConversation()
        #expect(model.messages.isEmpty)
        #expect(await starts.count == 2)
        #expect(model.conversations.records.count == 2, "the old conversation stays in the list")
    }

    /// Opening another conversation shows its transcript and starts the model from its history;
    /// removing it shows the one used last.
    @Test func openingAnotherConversationRestartsFromItsHistory() async throws {
        let histories = StartedHistories()
        let model = ChatModel { record in
            await histories.add(record.history)
            return ScriptedConversation(
                events: [.text("はい"), .finished(TurnStats(seconds: 0.5, passes: []))],
                entries: [.user("こんにちは"), .assistant("はい", calls: [])])
        }
        await model.begin()
        model.input = "こんにちは"
        await model.send()?.value
        let first = model.conversations.currentID
        await model.newConversation()
        model.input = "二つ目"
        await model.send()?.value

        await model.open(first)

        #expect(model.messages.map(\.text) == ["こんにちは", "はい"])
        #expect(await histories.all.last == [.user("こんにちは"), .assistant("はい", calls: [])])
        #expect(model.status == .ready)
        await model.delete(first)
        #expect(model.messages.map(\.text) == ["二つ目", "はい"])
    }

    /// The row offers 元に戻す after a tool changed something; the model hears about it with the next message.
    @Test func undoTakesBackAToolCallAndTellsTheModel() async throws {
        let undoer = FakeUndoer()
        let sent = SentMessages()
        let model = ChatModel(undoer: undoer) { _ in ScriptedConversation(events: SampleEvents.answerWithTool, received: sent) }
        await model.begin()
        model.input = "memo.txt を作って"
        await model.send()?.value
        let id = SampleEvents.createCall.id
        #expect(model.messages[1].undo == .available)

        await model.undo(id)?.value
        #expect(model.messages[1].undo == .done)
        #expect(await undoer.undone == [id])

        model.input = "ありがとう"
        await model.send()?.value
        let messages = await sent.all
        #expect(messages.first == "memo.txt を作って")
        #expect(messages.last?.hasPrefix("［ユーザーが元に戻した操作: ファイルを作る memo.txt") == true)
        #expect(messages.last?.hasSuffix("\nありがとう") == true)
    }

    /// An answer that does not finish (a page that keeps loading) can be stopped; a tool shown as
    /// running is then shown as stopped.
    @Test func stopEndsAnAnswerThatDoesNotFinish() async throws {
        let model = ChatModel { _ in ScriptedConversation(events: [.toolStarted(SampleEvents.createCall)], hangs: true) }
        await model.begin()
        model.input = "memo.txt を作って"
        let answer = model.send()
        for _ in 0..<1_000 where model.messages.count < 2 {
            await Task.yield()
        }
        model.stop()
        await answer?.value
        #expect(!model.isAnswering)
        #expect(model.messages.map(\.kind) == [.user, .tool(running: false), .notice(isError: false)])
        #expect(model.messages.last?.text == "止めました")
    }
}
