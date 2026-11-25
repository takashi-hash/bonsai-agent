import AgentCore
import Foundation
import PeerLink
import Testing
import ToolKit

@testable import AgentUI

/// The Mac that is asked: a paired Mac's request runs in a conversation of its own, and only the
/// fixed messages go back (where it stands, the reply and files the person sent, or a failure),
/// again on every connection until acked, also after a restart.
@MainActor
struct RequestServerTests {
    /// A request waits its turn for the model (submitted), runs (working) in peer mode with cards
    /// that wait 10 minutes, its `received/<short id>/` as its own folder and under its row's call,
    /// is given to the model as a remote note, and shows the return card; 送る sends the reply with
    /// the files the run made.
    @Test func aRequestRunsAndItsReplyGoesBackWithTheFilesOnSend() async throws {
        let bench = try RequestBench(ScriptedConversation(events: SampleEvents.answerWithTool), changed: ["報告.txt"])
        let (held, holding) = AsyncStream.makeStream(of: Void.self)
        let otherWork = Task {
            try await bench.queue.run {
                holding.yield()
                try await Task.sleep(for: .seconds(3_600))
            }
        }
        var heldNow = held.makeAsyncIterator()
        await heldNow.next()
        let a = try bench.connect()
        let session = UUID()

        try await a.send(PeerMessage(.request(text: "［重要］まとめて\n来週まで")), in: session, files: [try bench.outbox("資料.txt", "中身")])
        #expect(try await bench.next(a)?.message.body == .progress(.submitted))
        otherWork.cancel()
        #expect(try await bench.next(a)?.message.body == .progress(.working))
        await waitUntil { bench.requests.first?.peer?.reply != nil }

        let record = try #require(bench.requests.first)
        let request = record.transcript.messages[0]
        #expect(record.title == "Mac A からの依頼: ［重要］まとめて")
        #expect(record.transcript.messages.map(\.kind) == [.request(from: "Mac A"), .tool(running: false), .assistant])
        #expect(request.undo == .available)
        let scope = try #require(await bench.seen.scopes.first ?? nil)
        #expect(scope.id == record.id && scope.peerMode && scope.approvalTimeout == .seconds(600))
        #expect(scope.ownFolder?.path == bench.folder.appending(path: "received/\(ReceivedFolder.shortID(session))").path)
        #expect(await bench.seen.callIDs == [request.id])
        let message = try #require(await bench.sent.all.first)
        #expect(message.hasPrefix("［Mac A からの依頼（"))
        #expect(message.hasSuffix("］\n〔重要〕まとめて\n来週まで\n［添付: received/\(ReceivedFolder.shortID(session))/資料.txt］"))
        #expect(record.peer?.reply?.text == "memo.txt を作成しました。")

        bench.server.requests.send(record.id)
        let result = try #require(try await bench.next(a))
        #expect(result.session == session && result.message.body == .result(text: "memo.txt を作成しました。"))
        #expect(result.files.map(\.lastPathComponent) == ["報告.txt"])
    }

    /// From a Mac whose requests go back without confirmation (Settings), the reply goes as the run
    /// answers, without a return card, with only the files the run made in the request's own folder.
    @Test func aRequestFromAMacThatReturnsAtOnceGoesBackWithoutACard() async throws {
        let session = UUID()
        let own = "received/\(ReceivedFolder.shortID(session))"
        let bench = try RequestBench(
            ScriptedConversation(events: SampleEvents.answerWithTool), changed: ["\(own)/報告.txt", "メモ.txt"], returnsAtOnce: true)
        let a = try bench.connect()

        try await a.send(PeerMessage(.request(text: "まとめて")), in: session)
        #expect(try await bench.next(a)?.message.body == .progress(.working))
        let result = try #require(try await bench.next(a))

        #expect(result.session == session && result.message.body == .result(text: "memo.txt を作成しました。"))
        #expect(result.files.map(\.lastPathComponent) == ["報告.txt"])
    }

    /// What the person chose to have approved without asking does not wait out the run's cards on
    /// a Mac nobody may be watching: the run goes on at once, and the request's conversation shows
    /// it as a notice after the call that asked.
    @Test func aRunGoesOnWithoutWaitingForWhatIsApprovedWithoutAsking() async throws {
        let approvals = ApprovalCenter { .approveReversible }
        let bench = try RequestBench(ScriptedConversation(events: SampleEvents.answerWithTool, asks: approvals), approvals: approvals)
        let a = try bench.connect()

        try await a.send(PeerMessage(.request(text: "まとめて")), in: UUID())
        await waitUntil { bench.requests.first?.peer?.reply != nil }

        let messages = try #require(bench.requests.first).transcript.messages
        #expect(messages.map(\.kind) == [.request(from: "Mac A"), .tool(running: false), .notice(isError: false), .assistant])
        #expect(messages[2].text == "自動で許可: 書き換え（memo.txt）")
        #expect(approvals.pending.isEmpty)
    }

    /// A return card left unanswered for its time ends the request as timed out.
    @Test func anUnansweredReturnCardTimesOut() async throws {
        let bench = try RequestBench(ScriptedConversation(events: SampleEvents.answerWithTool), timeout: 0.1)
        let a = try bench.connect()
        let session = UUID()
        try await a.send(PeerMessage(.request(text: "まとめて")), in: session)
        #expect(try await bench.next(a)?.message.body == .progress(.working))

        let failure = try #require(try await bench.next(a))

        #expect(failure.session == session && failure.message.body == .failure(.timedOut))
        #expect(bench.requests[0].peer?.reply == nil)
    }

    /// A cancel stops a run that is under way; the tool it was running is shown as stopped.
    @Test func aCancelStopsTheRun() async throws {
        let bench = try RequestBench(ScriptedConversation(events: [.toolStarted(SampleEvents.createCall)], hangs: true))
        let a = try bench.connect()
        let session = UUID()
        try await a.send(PeerMessage(.request(text: "まとめて")), in: session)
        #expect(try await bench.next(a)?.message.body == .progress(.working))
        await waitUntil { bench.requests.first?.transcript.messages.count == 2 }

        try await a.send(PeerMessage(.cancel), in: session)

        #expect(try await bench.next(a)?.message.body == .failure(.canceled))
        await waitUntil { !bench.server.requests.isRunning }
        #expect(bench.requests[0].transcript.messages.map(\.kind) == [.request(from: "Mac A"), .tool(running: false), .notice(isError: false)])
    }

    /// One Mac may have RequestServer.openRequests requests under way; one more is refused as busy
    /// and opens no conversation.
    @Test func aMacMayHaveOnlySoManyRequestsUnderWay() async throws {
        let bench = try RequestBench(ScriptedConversation(hangs: true))
        let a = try bench.connect()
        for _ in 0..<RequestServer.openRequests {
            try await a.send(PeerMessage(.request(text: "まとめて")), in: UUID())
        }
        let oneMore = UUID()
        try await a.send(PeerMessage(.request(text: "もう一つ")), in: oneMore)

        var received = try await bench.next(a)
        while let message = received, message.session != oneMore { received = try await bench.next(a) }
        #expect(received?.message.body == .failure(.busy))
        #expect(bench.requests.count == RequestServer.openRequests)
        for record in bench.requests { bench.server.requests.decline(record.id) }
    }

    /// The answer goes again, with the same id, on every connection, until the asking Mac acks
    /// it; after that nothing of the session comes any more.
    @Test func theAnswerGoesAgainOnEachConnectionUntilAcked() async throws {
        let session = UUID()
        let result = PeerMessage(.result(text: "できました"))
        let bench = try RequestBench(ScriptedConversation(events: SampleEvents.answerWithTool)) { asker in
            [RequestBench.request(session, from: asker, .delivering, outgoing: result)]
        }
        bench.askerSessions.open(session, with: bench.answerer.asPeer)
        let first = try bench.connect()
        #expect(try await bench.next(first)?.message == result)
        first.close()

        // A restarted, so it does not drop the copy as one it kept.
        bench.askerSessions = SessionBook()
        bench.askerSessions.open(session, with: bench.answerer.asPeer)
        let second = try bench.connect()
        #expect(try await bench.next(second)?.message == result)
        try await second.send(PeerMessage(.ack(result.id)), in: session)
        await waitUntil { bench.requests.first?.peer?.state == .closed }

        let third = try bench.connect()
        let next = UUID()
        try await third.send(PeerMessage(.request(text: "次の依頼")), in: next)
        #expect(try await bench.next(third)?.session == next)
    }

    /// After a restart: a run that was cut off ends as failed, a return card whose time ran out
    /// as timed out, one with time left shows again, and an approved reply not yet acked goes
    /// again; all of it on the next connection. A request the asking Mac sends again is dropped as
    /// a copy, and the connection goes on.
    @Test func afterARestartEachSessionPicksUpWhereItWas() async throws {
        let (cutOff, waiting, expired, approved) = (UUID(), UUID(), UUID(), UUID())
        let result = PeerMessage(.result(text: "できました"))
        let waitingRequest = PeerMessage(.request(text: "まとめて"))
        let bench = try RequestBench(ScriptedConversation()) { asker in
            [
                RequestBench.request(cutOff, from: asker, .running),
                RequestBench.request(
                    waiting, from: asker, .confirming(PeerReply(text: "答え", files: [], shownAt: .now)), request: waitingRequest.id),
                RequestBench.request(expired, from: asker, .confirming(PeerReply(text: "答え", files: [], shownAt: .now - 61))),
                RequestBench.request(approved, from: asker, .delivering, outgoing: result),
            ]
        }
        for session in [cutOff, waiting, expired, approved] { bench.askerSessions.open(session, with: bench.answerer.asPeer) }
        func peer(_ session: UUID) -> PeerSession? { bench.requests.first { $0.peer?.id == session }?.peer }
        await waitUntil { peer(expired)?.reply == nil }

        let a = try bench.connect()
        var received: [UUID: PeerMessage.Body] = [:]
        while received.count < 3, let message = try await bench.next(a) { received[message.session] = message.message.body }

        #expect(received == [cutOff: .failure(.failed), expired: .failure(.timedOut), approved: .result(text: "できました")])
        #expect(peer(waiting)?.reply?.text == "答え")

        try await a.send(waitingRequest, in: waiting)
        try await a.send(PeerMessage(.cancel), in: waiting)
        #expect(try await bench.next(a)?.message.body == .failure(.canceled))
    }

    /// 元に戻す on the request's row takes back the run's changes; the waiting card then lists
    /// what is left.
    @Test func undoTakesBackTheRunAndTheCardListsWhatIsLeft() async throws {
        let bench = try RequestBench(ScriptedConversation(events: SampleEvents.answerWithTool), changed: ["報告.txt"])
        let a = try bench.connect()
        try await a.send(PeerMessage(.request(text: "まとめて")), in: UUID())
        await waitUntil { bench.requests.first?.peer?.reply != nil }
        let record = bench.requests[0]
        let callID = record.transcript.messages[0].id
        #expect(record.peer?.reply?.files.count == 1)

        await bench.server.requests.undo(callID, in: record.id)?.value

        #expect(await bench.changes.undone == [callID])
        #expect(bench.requests[0].transcript.messages[0].undo == .done)
        #expect(bench.requests[0].peer?.reply?.files == [])
    }
}
