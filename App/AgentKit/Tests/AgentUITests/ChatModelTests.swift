import AgentCore
import AgentFiles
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
        let model = ChatModel(compaction: Compaction(limit: 2_050, compactor: ScriptedCompactor(result: summary, delay: .milliseconds(50)))) { record in
            await started.add(record.history)
            return ScriptedConversation(events: [.text("答え"), .finished(stats)], entries: [.user("質問"), .assistant("答え", calls: [])])
        }
        await model.begin()
        model.input = "質問"
        await model.send()?.value
        #expect(model.contextTokens == 2_050)
        #expect(model.conversations.current.contextTokens == 2_050)

        await model.handover?.task?.value
        #expect(!model.isCompacting)
        #expect(model.contextTokens == nil)
        #expect(model.conversations.current.history == summary)
        #expect(await started.all == [[], summary])
        #expect(model.messages.map(\.kind) == [.user, .assistant, .notice(isError: false)])
        #expect(model.messages.last?.text.contains("整理") == true)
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

    /// A missing model asks for it (ModelSetupView); any other failure is shown as it is.
    @Test func aFailedStartIsShown() async throws {
        let missing = ChatModel { _ in throw AgentError.modelNotReady(.missing, folder: URL(filePath: "/nowhere")) }
        await missing.begin()
        #expect(missing.status == .needsModel)

        let model = ChatModel { _ in throw AgentError.invalidRequest("設定が壊れています") }
        await model.begin()
        #expect(model.status == .failed("設定が壊れています"))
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

    /// While the conversation is in use (here it is being handed over) no other one can be shown:
    /// what is running would finish on a conversation that is no longer on screen.
    @Test func cannotLeaveTheConversationWhileItIsInUse() async throws {
        let stats = TurnStats(seconds: 1, passes: [PassStats(cachedPromptTokens: 1_800, newPromptTokens: 200, generatedTokens: 50)])
        let model = ChatModel(compaction: Compaction(limit: 2_050, compactor: ScriptedCompactor(result: [], delay: .milliseconds(50)))) { _ in
            ScriptedConversation(events: [.text("答え"), .finished(stats)])
        }
        await model.begin()
        model.input = "質問"
        await model.send()?.value
        let current = model.conversations.currentID
        #expect(model.isCompacting)
        #expect(!model.canSwitch)
        #expect(model.canStop)

        await model.newConversation()
        await model.delete(current)

        #expect(model.conversations.currentID == current)
        #expect(model.conversations.records.count == 1)
        await model.handover?.task?.value
        #expect(model.canSwitch)
        #expect(model.messages.last?.text.contains("整理") == true)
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

    /// A long read shows how far it has come until the answer moves on; it is not kept in the chat.
    @Test func showsHowFarALongReadHasComeWhileItRuns() async throws {
        let model = ChatModel { _ in ScriptedConversation(events: [.reading(done: 1_024, of: 4_096)], hangs: true) }
        await model.begin()
        model.input = "この資料を読んで"
        let answer = model.send()
        for _ in 0..<1_000 where model.reading == nil {
            await Task.yield()
        }
        #expect(model.reading != nil)
        model.stop()
        await answer?.value
        #expect(model.reading == nil)
        #expect(model.messages.map(\.kind) == [.user, .notice(isError: false)])
    }

    /// Text is shown in batches: what came since the last one is still shown when the answer is stopped.
    @Test func stopKeepsTheTextThatWasNotShownYet() async throws {
        let sent = SentMessages()
        let model = ChatModel { _ in ScriptedConversation(events: [.text("途中まで")], received: sent, hangs: true) }
        await model.begin()
        model.input = "長い話をして"
        let answer = model.send()
        for _ in 0..<1_000 where await sent.all.isEmpty {
            await Task.yield()
        }
        model.stop()
        await answer?.value
        #expect(model.messages.map(\.text) == ["長い話をして", "途中まで", "止めました"])
    }

    /// A procedure the person started runs beside the conversation: its card follows the steps and
    /// offers 元に戻す, the record keeps the card, the model hears what the run made with the next
    /// message, and another run meanwhile is refused with a notice.
    @Test func runsAProcedureAndTellsTheModelWithTheNextMessage() async throws {
        let sent = SentMessages()
        let result = ProcedureResult(summary: "8 件を読み、報告.docx を書きました（2 段、1.8 秒）", outputs: ["報告.docx"], seconds: 1.8)
        let model = ChatModel(
            undoer: FakeUndoer(),
            procedures: ScriptedProcedures(events: [
                .stepStarted(0, detail: "報告.docx"), .stepFinished(0, seconds: 1.2), .stepStarted(1, detail: "「課題」"),
                .stepFinished(1, seconds: 0.1), .finished(result),
            ])
        ) { _ in
            ScriptedConversation(events: [.text("はい"), .finished(TurnStats(seconds: 0.5, passes: []))], received: sent)
        }
        await model.begin()
        model.input = "ありがとう"
        let run = model.runProcedure(Self.report, inputs: [:])
        #expect(model.isRunningProcedure)
        #expect(!model.canSend)
        #expect(model.runProcedure(Self.report, inputs: [:]) == nil)
        #expect(model.messages.last?.kind == .notice(isError: false), "a second run meanwhile is refused with a notice")
        await run?.value

        #expect(!model.isRunningProcedure)
        let card = model.messages[0]
        guard case .procedure = card.kind else {
            Issue.record("expected a procedure card, got \(card.kind)")
            return
        }
        #expect(card.undo == .available)
        #expect(model.conversations.current.transcript == model.transcript, "the record keeps the card")
        await model.send()?.value
        #expect(await sent.all == ["［定型処理「monthly-report」を実行しました: 8 件を読み、報告.docx を書きました（2 段、1.8 秒）］\nありがとう"])
    }

    /// Return and the send button: "/name" alone starts that procedure with its defaults, and the
    /// input is cleared once the run has started (kept when it could not); anything else is a
    /// message for the model.
    @Test func submitStartsAProcedureNamedAloneAndSendsAnythingElse() async throws {
        let sent = SentMessages()
        let done = ProcedureResult(summary: "できました", outputs: [], seconds: 0.1)
        let model = ChatModel(procedures: ScriptedProcedures(events: [.finished(done)])) { _ in
            ScriptedConversation(events: [.text("はい"), .finished(TurnStats(seconds: 0.5, passes: []))], received: sent)
        }
        model.input = "/monthly-report"
        #expect(model.submit(procedures: [Self.report]) == nil, "not before the model is ready")
        #expect(model.input == "/monthly-report")

        await model.begin()
        await model.submit(procedures: [Self.report])?.value
        #expect(model.input.isEmpty)
        guard case .procedure = model.messages.first?.kind else {
            Issue.record("expected a procedure card, got \(String(describing: model.messages.first?.kind))")
            return
        }
        model.input = "/monthly-report 先月分"
        await model.submit(procedures: [Self.report])?.value
        #expect(await sent.all.last?.hasSuffix("/monthly-report 先月分") == true)
    }

    /// A run that wrote its file and then failed (its 検査する did not pass, the usual failure)
    /// shows why on its card and still offers 元に戻す for the file.
    @Test func aFailedRunShowsTheErrorAndStillOffersUndo() async throws {
        let model = ChatModel(
            undoer: FakeUndoer(),
            procedures: ScriptedProcedures(
                events: [.stepStarted(0, detail: "報告.docx"), .stepFinished(0, seconds: 1.2), .stepStarted(1, detail: "「課題」")],
                failure: .invalidRequest("検査に落ちました: 「課題」がありません"))
        ) { _ in ScriptedConversation() }
        await model.begin()
        await model.runProcedure(Self.report, inputs: [:])?.value

        #expect(!model.isRunningProcedure)
        guard case .procedure(let progress)? = model.messages.last?.kind else {
            Issue.record("expected a procedure card, got \(String(describing: model.messages.last?.kind))")
            return
        }
        #expect(progress.error == "検査に落ちました: 「課題」がありません")
        #expect(model.messages.last?.undo == .available)
    }

    /// Writes the report, then checks it.
    static let report = ProcedureDefinition(
        name: "monthly-report", description: "報告書を作る", inputs: [], steps: [.write(path: "報告.docx"), .check(contains: ["課題"])],
        file: URL(fileURLWithPath: "/definitions/Procedures/monthly-report.md"))
}
