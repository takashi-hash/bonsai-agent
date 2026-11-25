import Foundation
import Testing
import ToolKit

@testable import AgentUI

/// A tool asking for approval waits until the person answers on screen; each card belongs to the
/// conversation whose work asked. What the person chose (ApprovalMode) may let it through without
/// asking, with a notice for that conversation instead.
@MainActor
struct ApprovalCenterTests {
    /// What each mode asks about; the rest it approves without asking.
    nonisolated static let asked: [(ApprovalMode, [ApprovalRequest.Reversibility])] = [
        (.askEachTime, [.reversible, .irreversible]),
        (.approveReversible, [.irreversible]),
        (.approveEverything, []),
    ]

    func waitUntil(_ center: ApprovalCenter, has count: Int) async {
        for _ in 0..<1_000 where center.pending.count < count {
            await Task.yield()
        }
    }

    /// What a conversation's tool asks, as the chat sets it around its answer (a request from the
    /// other Mac also sets how long its cards wait).
    nonisolated func ask(
        _ center: ApprovalCenter, _ target: String, _ reversibility: ApprovalRequest.Reversibility = .reversible, in conversation: UUID?,
        timeout: Duration? = nil
    ) async -> Bool {
        await ToolCallContext.$conversation.withValue(conversation.map { ConversationScope(id: $0, approvalTimeout: timeout) }) {
            await center.requestApproval(ApprovalRequest(action: "書き換え", target: target, reversibility: reversibility))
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

    /// Mode × whether it can be undone: what the mode asks about is a card the person answers, with
    /// no notice; the rest is approved at once, its notice kept for its conversation until that
    /// takes it. Outside any conversation nothing would show the notice, so it is declined in every mode.
    @Test(arguments: asked)
    func eachModeAsksAboutItsKindsAndApprovesTheRestWithANotice(_ mode: ApprovalMode, _ asked: [ApprovalRequest.Reversibility]) async {
        let center = ApprovalCenter { mode }
        let chat = UUID()
        for reversibility in [ApprovalRequest.Reversibility.reversible, .irreversible] {
            let answer = Task { await ask(center, "\(reversibility).txt", reversibility, in: chat) }
            if asked.contains(reversibility) {
                await waitUntil(center, has: 1)
                #expect(center.pending(in: chat).map(\.request.target) == ["\(reversibility).txt"])
                center.resolve(center.pending[0].id, approved: true)
            }
            #expect(await answer.value == true)
            #expect(center.pending.isEmpty)
        }

        let approved = [ApprovalRequest.Reversibility.reversible, .irreversible].filter { !asked.contains($0) }
        #expect(center.takeNotices(in: UUID()).isEmpty)
        #expect(center.takeNotices(in: chat) == approved.map { "自動で許可: 書き換え（\($0).txt）" })
        #expect(center.takeNotices(in: chat).isEmpty)
        #expect(await ask(center, "outside.txt", .reversible, in: nil) == false)
    }

    /// In a request from the other Mac, what the mode approves goes on at once instead of waiting
    /// out the card's time and counting as refused; what it still asks about waits and is refused
    /// when the time runs out, as before.
    @Test func aRequestFromTheOtherMacDoesNotWaitForWhatIsApprovedWithoutAsking() async throws {
        let center = ApprovalCenter { .approveReversible }
        let request = UUID()

        #expect(await ask(center, "memo.txt", .reversible, in: request, timeout: .seconds(600)) == true)
        #expect(await ask(center, "script", .irreversible, in: request, timeout: .milliseconds(50)) == false)

        #expect(center.takeNotices(in: request) == ["自動で許可: 書き換え（memo.txt）"])
        #expect(center.pending.isEmpty)
    }

    /// Asking once per answer holds whatever the mode: what the person refused earlier in the
    /// answer (asked while every card was shown) stays refused, without a card or a notice. An
    /// approval without asking is no refusal: it is not remembered or counted as one.
    @Test func aRefusalHoldsForTheAnswerAndAnApprovalWithoutAskingIsNone() async throws {
        let asking = ApprovalCenter()
        let automatic = ApprovalCenter { .approveEverything }
        let chat = UUID()
        let turn = TurnRecord()
        let request = ApprovalRequest(action: "書き換え", target: "memo.txt", reversibility: .reversible)

        let answers = await ToolCallContext.$turn.withValue(turn) {
            await ToolCallContext.$conversation.withValue(ConversationScope(id: chat)) {
                let refused = Task { await asking.requestApprovalOnce(request, key: "refused") }
                await waitUntil(asking, has: 1)
                asking.denyAll(in: chat)
                return [
                    await refused.value, await automatic.requestApprovalOnce(request, key: "refused"),
                    await automatic.requestApprovalOnce(request, key: "other"), await automatic.requestApprovalOnce(request, key: "other"),
                ]
            }
        }

        #expect(answers == [false, false, true, true])
        #expect(automatic.takeNotices(in: chat).count == 2)
        #expect(turn.refusals == 1)
        #expect(!turn.remembers("other"))
    }
}
