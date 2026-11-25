import Foundation
import PeerLink
import Testing

@testable import AgentUI

/// The Mac that asks, end to end with the Mac that is asked (its RequestServer and a scripted
/// model), in memory: the request goes with its files, where it stands comes back, and the ending
/// comes back with its files, is kept and acked; also after a restart, after a lost ack, after a
/// conversation was removed, and after dials that failed.
@MainActor
struct RequestClientTests {
    /// A request with a file runs on B (progress), B's person sends the reply with a file, A keeps
    /// it in `received/` and acks it, and B's session closes. The conversation is in peer mode from
    /// then on.
    @Test func aRequestWithAFileComesBackWithTheReplyAndItsFile() async throws {
        let b = try RequestBench(ScriptedConversation(events: SampleEvents.answerWithTool), changed: ["報告.txt"])
        let a = try AskingBench(b)
        let chat = a.conversations.currentID

        let asked = a.requests.ask("資料.txt をまとめて", sending: "資料.txt をまとめて", files: [try b.outbox("資料.txt", "中身")], to: a.b, in: chat)
        await waitUntil { b.requests.first?.peer?.reply != nil && a.session(asked.id)?.state == .progressing(.working) }

        #expect(a.session(asked.id)?.state == .progressing(.working) && a.session(asked.id)?.outgoing == nil)
        #expect(await b.sent.all.first?.hasSuffix("［添付: received/\(ReceivedFileWriter.shortID(asked.id))/資料.txt］") == true)
        #expect(!a.conversations.current.peerMode)

        b.server.requests.send(b.requests[0].id)
        await waitUntil { b.requests.first?.peer?.state == .closed }

        let ended = try #require(a.session(asked.id))
        let file = a.folder.appending(path: "received/\(ReceivedFileWriter.shortID(asked.id))/報告.txt")
        #expect(b.requests[0].peer?.state == .closed)
        #expect(ended.state == .ended(.result(text: "memo.txt を作成しました。", files: [file])))
        #expect(try String(contentsOf: file, encoding: .utf8) == "報告.txt")
        #expect(ended.endingID != nil && ended.endedAt != nil)
        #expect(a.conversations.current.peerMode)
    }

    /// 取り消す ends the request on A at once and sends a cancel; B stops its run and answers
    /// `canceled`, which A acks.
    @Test func aCancelStopsTheRunOnTheOtherMac() async throws {
        let b = try RequestBench(ScriptedConversation(events: [.toolStarted(SampleEvents.createCall)], hangs: true))
        let a = try AskingBench(b)
        let asked = a.requests.ask("まとめて", sending: "まとめて", files: [], to: a.b, in: a.conversations.currentID)
        await waitUntil { a.session(asked.id)?.state == .progressing(.working) }

        a.requests.cancel(asked.id)

        #expect(a.session(asked.id)?.state == .ended(.failure(.canceled)))
        await waitUntil { b.requests.first?.peer?.state == .closed }
        #expect(b.requests[0].peer?.state == .closed)
        #expect(a.session(asked.id)?.outgoing == nil && a.session(asked.id)?.endingID != nil)
        #expect(!a.conversations.current.peerMode)
    }

    /// After a restart A dials B for the request still waiting, opening its sessions with the
    /// endings it kept: B sends again a result whose ack was lost, A knows the copy and acks it
    /// again, and B's session closes; the waiting request goes and runs.
    @Test func afterARestartWaitingRequestsGoAndALostAckIsSentAgain() async throws {
        let (delivered, waiting) = (UUID(), UUID())
        let result = PeerMessage(.result(text: "できました"))
        let b = try RequestBench(ScriptedConversation(hangs: true)) { asker in
            [RequestBench.request(delivered, from: asker, .delivering, outgoing: result)]
        }
        let peer = b.answerer.asPeer
        var kept = AskingSession(
            peerID: peer.deviceID, peerName: peer.name, id: delivered, task: "まとめて", sentAt: .now, state: .ended(.result(text: "できました", files: [])))
        kept.endingID = result.id
        let open = AskingSession(
            peerID: peer.deviceID, peerName: peer.name, id: waiting, task: "次", sentAt: .now, state: .sending,
            outgoing: .init(message: PeerMessage(.request(text: "次")), files: []))
        var record = ConversationRecord()
        record.asked = [kept, open]
        let a = try AskingBench(b, records: [record])

        a.client.start()

        await waitUntil { b.requests.count == 2 && b.requests[0].peer?.state == .closed && a.session(waiting)?.state == .progressing(.working) }
        #expect(b.requests[0].peer?.state == .closed)
        #expect(a.session(delivered) == kept)
        #expect(a.session(waiting)?.state == .progressing(.working))
        for record in b.requests where record.peer?.isUnderWay == true { b.server.requests.decline(record.id) }
    }

    /// Removing a conversation while its request runs on B cancels it there; B's answer to the
    /// cancel is acked for the forgotten session, which then needs nothing more.
    @Test func removingAConversationCancelsItsRequest() async throws {
        let b = try RequestBench(ScriptedConversation(events: [.toolStarted(SampleEvents.createCall)], hangs: true))
        let a = try AskingBench(b)
        let asked = a.requests.ask("まとめて", sending: "まとめて", files: [], to: a.b, in: a.conversations.currentID)
        await waitUntil { a.session(asked.id)?.state == .progressing(.working) }
        let record = a.conversations.current

        a.requests.forget(record)
        a.conversations.remove(record.id)

        #expect(a.requests.forgotten == [ForgottenSession(peerID: a.b.deviceID, id: asked.id)])
        await waitUntil { b.requests.first?.peer?.state == .closed && a.requests.forgotten.isEmpty }
        #expect(b.requests[0].peer?.state == .closed)
        #expect(a.requests.forgotten.isEmpty)
    }

    /// A removed a conversation while its request was working, out of reach, then restarted. B sends
    /// its result for that forgotten session first on the next connection: A acks it and removes
    /// its file, and a new request to B goes through on the same connection.
    @Test func anAnswerForARemovedConversationDoesNotBlockTheNextRequest() async throws {
        let forgotten = UUID()
        let file = FileManager.default.temporaryDirectory.appending(path: "result-\(UUID().uuidString).txt")
        try Data("報告".utf8).write(to: file)
        defer { try? FileManager.default.removeItem(at: file) }
        let b = try RequestBench(ScriptedConversation(hangs: true)) { asker in
            [RequestBench.request(forgotten, from: asker, .delivering, outgoing: PeerMessage(.result(text: "できました")), files: [file])]
        }
        var record = ConversationRecord()
        record.asked = [
            AskingSession(
                peerID: b.answerer.asPeer.deviceID, peerName: "Mac B", id: forgotten, task: "まとめて", sentAt: .now, state: .progressing(.working))
        ]
        let before = try AskingBench(b, records: [record])
        before.requests.forget(record)
        before.conversations.remove(record.id)

        let a = try AskingBench(b, forgotten: before.requests.forgotten)
        let next = a.requests.ask("次", sending: "次", files: [], to: a.b, in: a.conversations.currentID)

        await waitUntil { b.requests.first?.peer?.state == .closed && a.session(next.id)?.state == .progressing(.working) }
        let received = a.folder.appending(path: "received/\(ReceivedFileWriter.shortID(forgotten))")
        #expect(b.requests[0].peer?.state == .closed)
        #expect(a.requests.forgotten.isEmpty)
        #expect(FileManager.default.fileExists(atPath: received.path))
        #expect(!FileManager.default.fileExists(atPath: received.appending(path: file.lastPathComponent).path))
        #expect(a.session(next.id)?.state == .progressing(.working))
        for record in b.requests where record.peer?.isUnderWay == true { b.server.requests.decline(record.id) }
    }

    /// Turning 「ほかの Mac とつなぐ」 on (dialNow) cuts a pause short: the request goes at once.
    @Test func dialNowDoesNotWaitOutThePause() async throws {
        let b = try RequestBench(ScriptedConversation(hangs: true))
        let a = try AskingBench(b, failing: 1, waits: true)
        _ = a.requests.ask("まとめて", sending: "まとめて", files: [], to: a.b, in: a.conversations.currentID)
        for _ in 0..<1_000 where await a.pauses.all.isEmpty {
            try await Task.sleep(for: .milliseconds(5))
        }

        a.client.dialNow()

        await waitUntil { b.requests.count == 1 }
        #expect(b.requests.count == 1)
        b.server.requests.decline(b.requests[0].id)
    }

    /// While B cannot be reached, A dials again after 10 seconds, then twice as long each time up to
    /// 2 minutes; once through, the request goes.
    @Test func dialingAgainWaitsLongerEachTimeUpToTwoMinutes() async throws {
        let b = try RequestBench(ScriptedConversation(hangs: true))
        let a = try AskingBench(b, failing: 6)

        _ = a.requests.ask("まとめて", sending: "まとめて", files: [], to: a.b, in: a.conversations.currentID)

        await waitUntil { b.requests.count == 1 }
        #expect(await a.pauses.all == [10, 20, 40, 80, 120, 120].map { Duration.seconds($0) })
        b.server.requests.decline(b.requests[0].id)
    }
}
