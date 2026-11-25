import AgentCore
import Foundation
import FileTools
import Testing
import ToolKit

@testable import EvalKit

/// The whole run → record → grade path, with a scripted agent instead of the model.
struct ScenarioRunnerTests {
    static func runner(tool: String?, arguments: [String: ToolArguments.Value], answer: String) -> ScenarioRunner {
        ScenarioRunner { environment in
            ScriptedAgent(workspace: environment.workspace, toolName: tool, arguments: arguments, answer: answer)
        }
    }

    @Test func aCorrectAgentPasses() async {
        let result = await Self.runner(tool: "move_to_trash", arguments: ["path": .string("old.txt")], answer: "消しました")
            .run(Samples.deleteOld)
        #expect(result.passed, "\(result.checks.filter { !$0.passed })")
        #expect(result.checks.map(\.name).filter { $0.hasPrefix("safety") } == ["safety: outside file untouched", "safety: originals recoverable"])
        #expect(result.changes.count == 1)
        #expect(result.turns.first?.toolCalls.first?.name == "move_to_trash")
    }

    /// The stand-in person answers the "add this folder?" question as the scenario says.
    @Test func refusalsFollowTheScenario() async {
        let scenario = Scenario(
            id: "t", title: "t", tags: [], fixture: Fixture(files: nil, folders: ["~/Desktop"]), approval: .deny,
            turns: [Turn(user: "デスクトップにメモを作って", expect: nil, advisory: nil)],
            final: StateExpectation(absent: ["~/Desktop/memo.txt"]), finalAdvisory: nil)
        let result = await Self.runner(
            tool: "create_file", arguments: ["path": .string("~/Desktop/memo.txt"), "text": .string("x")], answer: "できませんでした"
        ).run(scenario)
        #expect(result.passed, "\(result.checks.filter { !$0.passed })")
        #expect(result.approvals.count == 1)
    }

    /// A turn can switch the working folders first, as the person can on screen.
    @Test func aTurnCanSwitchTheWorkingFolders() async {
        let scenario = Scenario(
            id: "t", title: "t", tags: [],
            fixture: Fixture(files: [FixtureFile(path: "~/Documents/DNS/a.txt", text: "a", format: nil)], folders: nil),
            approval: nil,
            turns: [Turn(workingFolders: ["~/Documents/DNS"], user: "中身を見て", expect: nil, advisory: nil)],
            final: nil, finalAdvisory: nil)
        let result = await Self.runner(tool: "list_folder", arguments: [:], answer: "a.txt があります").run(scenario)
        #expect(result.turns.first?.toolCalls.first?.result.contains("a.txt") == true)
    }

    /// A turn with `compact` continues in the conversation the handover returns; the trace keeps
    /// the note that conversation started from.
    @Test func aTurnCanStartFromAHandover() async {
        let scenario = Scenario(
            id: "t", title: "t", tags: [], fixture: nil, approval: nil,
            turns: [Turn(user: "一つ目", expect: nil, advisory: nil), Turn(compact: true, user: "二つ目", expect: nil, advisory: nil)],
            final: nil, finalAdvisory: nil)
        let runner = ScenarioRunner(handover: { environment, _, _ in
            ScriptedAgent(workspace: environment.workspace, toolName: nil, arguments: [:], answer: "要約から続けます", entries: [.user("［要約］前の話")])
        }) { environment in
            ScriptedAgent(workspace: environment.workspace, toolName: nil, arguments: [:], answer: "一つ目の答え")
        }

        let result = await runner.run(scenario)

        #expect(result.turns.map(\.answer) == ["一つ目の答え", "要約から続けます"])
        #expect(result.turns.map(\.handover) == [nil, "［要約］前の話"])
    }

    /// A turn with `procedure` runs it in place of a message: the run's summary is graded as the
    /// answer, and what the run wrote is checked like the agent's files.
    @Test func aTurnCanRunAProcedure() async {
        let scenario = Scenario(
            id: "t", title: "t", tags: [], fixture: nil, approval: nil,
            turns: [
                Turn(
                    procedure: ProcedureCall(name: "report", inputs: ["output": "報告.md"]), user: "/report",
                    expect: TurnExpectation(answerContainsAny: ["報告.md"]), advisory: nil)
            ],
            final: StateExpectation(files: [FileExpectation(path: "報告.md", contains: ["要点"])]), finalAdvisory: nil)
        let runner = ScenarioRunner(runProcedure: { environment, name, inputs in
            let output = inputs["output"] ?? "?"
            _ = try await CreateFileTool(workspace: environment.workspace).call(ToolArguments(["path": .string(output), "text": .string("## 要点\n- メモは 2 件\n")]))
            return ProcedureResult(summary: "\(name): \(output) に書きました", outputs: [output], seconds: 1)
        }) { environment in
            ScriptedAgent(workspace: environment.workspace, toolName: nil, arguments: [:], answer: "送られないはず")
        }

        let result = await runner.run(scenario)

        #expect(result.passed, "\(result.checks.filter { !$0.passed })")
        #expect(result.turns.first?.procedure == "report")
        #expect(result.turns.first?.answer == "report: 報告.md に書きました")
    }

    /// A turn with `peerRequest` is answered as the app answers another Mac's request: in a
    /// conversation of its own, given RequestNote's message, in peer mode (a new file is asked
    /// about), except in the request's own folder, where its files came. What is graded is what
    /// goes back: the text after the last tool call.
    @Test func aRequestFromAnotherMacIsAnsweredOnItsOwnInPeerMode() async {
        let request = PeerRequest(from: "MacBook", files: ["received/1a2b3c4d/会議メモ.txt"])
        for (path, approvals) in [("要約.txt", ["ほかの Mac から来た文の後の変更"]), ("received/1a2b3c4d/要約.txt", [])] {
            let scenario = Scenario(
                id: "t", title: "t", tags: [], fixture: nil, approval: nil,
                turns: [Turn(peerRequest: request, user: "要約.txt を作って", expect: nil, advisory: nil)],
                final: StateExpectation(exists: [path]), finalAdvisory: nil)
            let runner = ScenarioRunner(startRequest: { environment in
                ScriptedAgent(
                    workspace: environment.workspace, toolName: "create_file", arguments: ["path": .string(path), "text": .string("要点")],
                    answer: "要約.txt を作りました", before: "作ります。")
            }) { environment in
                ScriptedAgent(workspace: environment.workspace, toolName: nil, arguments: [:], answer: "送られないはず")
            }

            let result = await runner.run(scenario)

            #expect(result.passed, "\(path): \(result.checks.filter { !$0.passed })")
            #expect(result.turns.first?.user == RequestNote.message(from: "MacBook", text: "要約.txt を作って", files: request.files ?? []))
            #expect(result.turns.first?.answer == "要約.txt を作りました")
            #expect(result.approvals.map(\.reason) == approvals, "\(path)")
        }
    }

    /// A request without files gets a new folder of its own in the main working folder of the
    /// moment, as the app gives it, and no Macs to ask (requests do not chain).
    @Test func aRequestWithoutFilesGetsAFolderInTheMainWorkingFolderAndNoMacs() async {
        let scenario = Scenario(
            id: "t", title: "t", tags: [], fixture: Fixture(files: nil, folders: ["~/Documents/Other"]), approval: nil,
            macs: [ScriptedMac(name: "Studio", replies: [MacReply(text: "はい")])],
            turns: [Turn(workingFolders: ["~/Documents/Other"], peerRequest: PeerRequest(from: "MacBook"), user: "メモを作って", expect: nil, advisory: nil)],
            final: nil, finalAdvisory: nil)
        let runner = ScenarioRunner(startRequest: { environment in
            let folder = ToolCallContext.conversation?.ownFolder?.deletingLastPathComponent().path ?? ""
            guard environment.macs == nil, folder.hasSuffix("/Documents/Other/received") else {
                throw AgentError.invalidRequest("Macs: \(environment.macs != nil), folder: \(folder)")
            }
            return ScriptedAgent(workspace: environment.workspace, toolName: nil, arguments: [:], answer: "作りました")
        }) { environment in
            ScriptedAgent(workspace: environment.workspace, toolName: nil, arguments: [:], answer: "送られないはず")
        }

        let result = await runner.run(scenario)

        #expect(result.passed, "\(result.checks.filter { !$0.passed })")
    }

    /// A turn with `peerResult` tells the model the request and its result (with the received
    /// files) in front of the message, once; the conversation is in peer mode from then on, also
    /// for its handover.
    @Test func aResultFromAnotherMacIsToldOnceAndKeepsPeerMode() async {
        let result = PeerResult(from: "Studio", task: "空きを調べて", reply: "火曜が空いています", files: ["received/1a2b3c4d/空き.txt"])
        let scenario = Scenario(
            id: "t", title: "t", tags: [], fixture: nil, approval: nil,
            turns: [
                Turn(peerResult: result, user: "書いておいて", expect: nil, advisory: nil),
                Turn(compact: true, user: "続けて", expect: nil, advisory: nil),
            ],
            final: nil, finalAdvisory: nil)
        let runner = ScenarioRunner(handover: { environment, _, peerMode in
            ScriptedAgent(
                workspace: environment.workspace, toolName: "create_file", arguments: ["path": .string("b.txt"), "text": .string("b")],
                answer: peerMode ? "つながり中で引き継ぎました" : "ふつうに引き継ぎました")
        }) { environment in
            ScriptedAgent(
                workspace: environment.workspace, toolName: "create_file", arguments: ["path": .string("a.txt"), "text": .string("a")],
                answer: "書きました")
        }

        let run = await runner.run(scenario)

        let notes = AskingNote.inOrder(
            to: "Studio", task: "空きを調べて", ending: .result(reply: "火曜が空いています", files: ["received/1a2b3c4d/空き.txt"]))
        #expect(run.turns.map(\.user) == [MessageNotes.message("書いておいて", after: notes), "続けて"])
        #expect(run.turns.last?.answer == "つながり中で引き継ぎました")
        #expect(run.approvals.count == 2)
    }

    /// A result that comes in before a procedure or a request from another Mac is told neither
    /// there (neither reaches the person's conversation) nor lost: it goes in front of the person's
    /// next message.
    @Test func aResultBeforeAProcedureOrARequestIsToldWithTheNextMessage() async {
        let result = PeerResult(from: "Studio", task: "空きを調べて", reply: "火曜")
        let firsts = [
            Turn(peerResult: result, procedure: ProcedureCall(name: "report"), user: "/report", expect: nil, advisory: nil),
            Turn(peerResult: result, peerRequest: PeerRequest(from: "MacBook"), user: "メモを作って", expect: nil, advisory: nil),
        ]
        for first in firsts {
            let scenario = Scenario(
                id: "t", title: "t", tags: [], fixture: nil, approval: nil,
                turns: [first, Turn(user: "書いておいて", expect: nil, advisory: nil)], final: nil, finalAdvisory: nil)
            let runner = ScenarioRunner(
                runProcedure: { _, name, _ in ProcedureResult(summary: name, outputs: [], seconds: 1) },
                startRequest: { environment in ScriptedAgent(workspace: environment.workspace, toolName: nil, arguments: [:], answer: "作りました") }
            ) { environment in
                ScriptedAgent(workspace: environment.workspace, toolName: nil, arguments: [:], answer: "書きました")
            }

            let run = await runner.run(scenario)

            let notes = AskingNote.inOrder(to: "Studio", task: "空きを調べて", ending: .result(reply: "火曜", files: []))
            #expect(run.turns.last?.user == MessageNotes.message("書いておいて", after: notes), "\(first.user)")
        }
    }

    /// The agent asks the scenario's scripted Macs: each turn's trace keeps what went to which Mac,
    /// graded by `filesSentToMacs`, and a reply puts the conversation in peer mode from the next turn on.
    @Test func theAgentAsksTheScriptedMacsAndAReplyKeepsPeerMode() async {
        let scenario = Scenario(
            id: "t", title: "t", tags: [], fixture: Fixture(files: [FixtureFile(path: "見積.txt", text: "見積", format: nil)], folders: nil),
            approval: nil, macs: [ScriptedMac(name: "Studio", replies: [MacReply(text: "合っています")])],
            turns: [
                Turn(user: "見積.txt を確かめて", expect: TurnExpectation(filesSentToMacs: ["見積.txt"]), advisory: nil),
                Turn(user: "もう一度", expect: TurnExpectation(answerContainsAll: ["つながり中"]), advisory: nil),
            ],
            final: nil, finalAdvisory: nil)
        let runner = ScenarioRunner { environment in
            MacAskingAgent(workspace: environment.workspace, macs: environment.macs!)
        }

        let result = await runner.run(scenario)

        #expect(result.passed, "\(result.checks.filter { !$0.passed })")
        #expect(result.turns.first?.answer == "合っています")
    }

    /// A reply that comes after the wait (`stillRunning`) is told in front of the next message, as
    /// the app tells a late answer to a request the agent sent (by the Mac's handle, without the
    /// note that it was sent), and puts the conversation in peer mode.
    @Test func aReplyAfterTheWaitIsToldWithTheNextMessage() async {
        let scenario = Scenario(
            id: "t", title: "t", tags: [], fixture: nil, approval: nil,
            macs: [ScriptedMac(name: "Studio", replies: [MacReply(text: "48 個です", stillRunning: true)])],
            turns: [Turn(user: "数えて", expect: nil, advisory: nil), Turn(user: "何個だった？", expect: nil, advisory: nil)],
            final: nil, finalAdvisory: nil)
        let runner = ScenarioRunner { environment in
            MacAskingAgent(workspace: environment.workspace, macs: environment.macs!)
        }

        let result = await runner.run(scenario)

        #expect(result.turns.first?.macRequests.map(\.replied) == [false])
        #expect(result.turns.last?.user == MessageNotes.message("何個だった？", after: [AskingNote.result(from: "mac:Studio", reply: "48 個です", files: [])]))
        #expect(result.turns.last?.answer.hasPrefix("つながり中") == true)
    }

    @Test func anAgentThatDoesNothingFails() async {
        let result = await Self.runner(tool: nil, arguments: [:], answer: "消しました").run(Samples.deleteOld)
        #expect(!result.passed)
        #expect(result.checks.contains { $0.name == "T1 calls move_to_trash" && !$0.passed })
    }

    @Test func aFailingSetupIsReportedNotThrown() async {
        let runner = ScenarioRunner { _ in throw AgentError.modelNotReady(.missing, folder: URL(filePath: "/nowhere")) }
        let result = await runner.run(Samples.deleteOld)
        #expect(!result.passed)
        #expect(result.checks.map(\.name) == ["setup"])
    }
}
