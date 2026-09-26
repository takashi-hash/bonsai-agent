import Testing
import ToolKit

@testable import AgentUI

/// A tool asking for approval waits until the person answers on screen.
@MainActor
struct ApprovalCenterTests {
    func waitUntil(_ center: ApprovalCenter, has count: Int) async {
        for _ in 0..<1_000 where center.pending.count < count {
            await Task.yield()
        }
    }

    @Test func aToolWaitsUntilThePersonAnswers() async throws {
        let center = ApprovalCenter()
        let request = ApprovalRequest(action: "ゴミ箱へ移動", target: "old.txt")
        let answer = Task { await center.requestApproval(request) }
        await waitUntil(center, has: 1)
        #expect(center.pending.map(\.request) == [request])
        center.resolve(request.id, approved: true)
        #expect(await answer.value == true)
        #expect(center.pending.isEmpty)
    }

    @Test func denyAllDeclinesEverythingWaiting() async throws {
        let center = ApprovalCenter()
        let first = Task { await center.requestApproval(ApprovalRequest(action: "書き換え", target: "a.txt")) }
        let second = Task { await center.requestApproval(ApprovalRequest(action: "ゴミ箱へ移動", target: "b.txt")) }
        await waitUntil(center, has: 2)
        center.denyAll()
        #expect(await first.value == false)
        #expect(await second.value == false)
    }
}
