import Foundation
import Testing
import ToolKit

@testable import AgentUI

/// A tool asking for approval waits until the person answers on screen; each card belongs to the
/// conversation whose work asked.
@MainActor
struct ApprovalCenterTests {
    func waitUntil(_ center: ApprovalCenter, has count: Int) async {
        for _ in 0..<1_000 where center.pending.count < count {
            await Task.yield()
        }
    }

    /// What a conversation's tool asks, as the chat sets it around its answer (a request from the
    /// other Mac also sets how long its cards wait).
    nonisolated func ask(_ center: ApprovalCenter, _ target: String, in conversation: UUID?, timeout: Duration? = nil) async -> Bool {
        await ToolCallContext.$conversation.withValue(conversation.map { ConversationScope(id: $0, approvalTimeout: timeout) }) {
            await center.requestApproval(ApprovalRequest(action: "書き換え", target: target))
        }
    }

    @Test func aToolWaitsUntilThePersonAnswers() async throws {
        let center = ApprovalCenter()
        let shown = UUID()
        let answer = Task { await ask(center, "old.txt", in: shown) }
        await waitUntil(center, has: 1)
        #expect(center.pending(in: shown).map(\.request.target) == ["old.txt"])
        center.resolve(center.pending[0].id, approved: true)
        #expect(await answer.value == true)
        #expect(center.pending.isEmpty)
    }

    /// The conversation on screen shows its own cards only, and stopping it (or leaving it for a
    /// new one) declines only those; another conversation's card keeps waiting. A request from
    /// outside any conversation would have no screen to show it, so it is declined at once.
    @Test func cardsBelongToTheConversationWhoseWorkAsked() async throws {
        let center = ApprovalCenter()
        let shown = UUID()
        let other = UUID()
        let first = Task { await ask(center, "a.txt", in: shown) }
        let second = Task { await ask(center, "b.txt", in: shown) }
        let elsewhere = Task { await ask(center, "c.txt", in: other) }
        await waitUntil(center, has: 3)
        #expect(Set(center.pending(in: shown).map(\.request.target)) == ["a.txt", "b.txt"])

        center.denyAll(in: shown)

        #expect(await first.value == false)
        #expect(await second.value == false)
        #expect(center.pending(in: other).map(\.request.target) == ["c.txt"])
        center.denyAll(in: other)
        #expect(await elsewhere.value == false)
        #expect(await ask(center, "d.txt", in: nil) == false)
        #expect(center.pending.isEmpty)
    }

    /// A card of a conversation whose cards wait only so long (a request from the other Mac, which
    /// nobody may be watching) counts as refused when the time runs out, and leaves the screen; a
    /// card without a limit keeps waiting for the person.
    @Test func aCardWithATimeLimitIsDeclinedWhenItRunsOut() async throws {
        let center = ApprovalCenter()
        let chat = UUID()
        let patient = Task { await ask(center, "a.txt", in: chat) }
        await waitUntil(center, has: 1)

        #expect(await ask(center, "b.txt", in: UUID(), timeout: .milliseconds(50)) == false)

        #expect(center.pending.map(\.request.target) == ["a.txt"])
        center.denyAll(in: chat)
        #expect(await patient.value == false)
    }
}
