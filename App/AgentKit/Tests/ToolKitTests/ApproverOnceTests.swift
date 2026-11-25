import Testing
import ToolKit

/// Asking once per answer: what the person refused is not asked about again in the same answer,
/// and the refusal is noted in the answer's record. The tools' own tests check that they ask this way.
struct ApproverOnceTests {
    let request = ApprovalRequest(action: "フォームを送信", target: "注文", detail: "「注文する」を押す", reversibility: .irreversible)

    @Test func aRefusalIsRememberedForTheAnswerAndNoted() async {
        let approver = RecordingApprover(approves: false)
        let turn = TurnRecord()

        let answers = await ToolCallContext.$turn.withValue(turn) {
            [
                await approver.requestApprovalOnce(request, key: "order"), await approver.requestApprovalOnce(request, key: "order"),
                await approver.requestApprovalOnce(request, key: "post"),
            ]
        }

        #expect(answers == [false, false, false])
        #expect(await approver.requests.count == 2, "the same key is not asked about again; another one is")
        #expect(turn.refusals == 2)
    }

    @Test func whatThePersonAllowedIsAskedAboutEachTime() async {
        let approver = RecordingApprover(approves: true)
        let turn = TurnRecord()

        let answers = await ToolCallContext.$turn.withValue(turn) {
            [await approver.requestApprovalOnce(request, key: "order"), await approver.requestApprovalOnce(request, key: "order")]
        }

        #expect(answers == [true, true])
        #expect(await approver.requests.count == 2)
        #expect(turn.refusals == 0)
    }
}
