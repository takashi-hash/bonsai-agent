import AgentCore
import Foundation
import PeerLink
import Testing
import ToolKit

@testable import AgentUI

/// The agent's requests to the paired Macs (AgentAsking, what ask_agent asks through), end to end
/// with the Mac that is asked (its RequestServer and a scripted model) in memory: the same sessions
/// as the person's, marked as the agent's, never told to the model as sent; the answer comes back to
/// the waiting call and counts as told, or, past the wait, in front of the next message.
@MainActor
struct AgentAskingTests {
    /// The asking answer gives the model up while it waits (ModelQueue.yielding, as ask_agent does),
    /// so the request runs on the other Mac even when both share one model queue, as two Macs asking
    /// each other would: the reply comes back to the call, the model is not told it again, and the
    /// conversation is in peer mode.
    @Test func theAnswerComesBackWhileTheModelIsGivenUp() async throws {
        let b = try RequestBench(ScriptedConversation(events: [.text("火曜が空いています")]), returnsAtOnce: true)
        let a = try AskingBench(b)
        let asking = AgentAsking(requests: a.requests) { [a.b] }
        let chat = a.conversations.currentID

        let answer = try await b.queue.run {
            let id = try asking.send("空きを調べて", as: "空きを調べて", files: [], to: asking.macs()[0], in: chat)
            return try await ModelQueue.yielding { await asking.answer(to: id) }
        }

        let session = try #require(a.conversations.current.asked.first)
        #expect(answer == .result("火曜が空いています", files: []))
        #expect(session.byAgent && session.told == .ending)
        #expect(a.requests.notes(for: chat).isEmpty)
        #expect(a.conversations.current.peerMode)
    }

    /// A request not over within the wait goes on; the model, which knows it asked, is told only
    /// how it ended, in front of the next message.
    @Test func anAnswerPastTheWaitIsToldWithTheNextMessage() async throws {
        let b = try RequestBench(ScriptedConversation(events: [.text("火曜が空いています")]))
        let a = try AskingBench(b)
        let asking = AgentAsking(requests: a.requests, peers: { [a.b] }, wait: .milliseconds(50))
        let chat = a.conversations.currentID

        let id = try asking.send("空きを調べて", as: "空きを調べて", files: [], to: asking.macs()[0], in: chat)
        #expect(await asking.answer(to: id) == .stillRunning)
        await waitUntil { b.requests.first?.peer?.reply != nil }
        b.server.requests.send(b.requests[0].id)
        await waitUntil { a.session(id)?.isOpen == false }

        #expect(
            a.requests.notes(for: chat) == [
                AskingNote.result(from: "Mac B", reply: "火曜が空いています", files: [])
            ])
        #expect(a.requests.notes(for: chat).isEmpty)
    }

    /// A conversation that answers another Mac's request never asks one (requests do not chain),
    /// and a Mac no longer paired is out of reach; neither leaves a session behind.
    @Test func noRequestGoesFromARequestConversationOrToAMacNoLongerPaired() throws {
        let request = ConversationRecord(peer: PeerSession(peerID: "mac-a", peerName: "Mac A", id: UUID(), requestID: UUID(), state: .running))
        let conversations = ConversationList(records: [request])
        let studio = try TestMac("Studio").asPeer
        let asking = AgentAsking(requests: OutgoingRequests(conversations: conversations)) { [studio] }
        let mac = asking.macs()[0]

        #expect(throws: MacAskingError.notFromHere) { try asking.send("まとめて", as: "まとめて", files: [], to: mac, in: request.id) }
        let gone = AskableMac(id: "gone", handle: "mac:Gone", name: "Gone")
        #expect(throws: MacAskingError.notAskable("mac:Gone")) {
            try asking.send("まとめて", as: "まとめて", files: [], to: gone, in: conversations.currentID)
        }
        #expect(conversations.records.allSatisfy { $0.asked.isEmpty })
    }
}
