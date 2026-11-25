import AgentCore
import ToolKit

/// Plays back fixed procedure events instead of carrying a procedure out; with a `failure`, the run
/// fails with it after the events (as one whose 検査する did not pass does). With `asks`, it first
/// asks for an approval there, as a step writing outside the working folders does.
struct ScriptedProcedures: ProcedureRunning {
    var events: [ProcedureEvent] = []
    var failure: AgentError?
    var asks: (any Approver)?

    func run(_ name: String, inputs: [String: String]) -> AsyncThrowingStream<ProcedureEvent, Error> {
        AnswerStream.run { continuation in
            _ = await asks?.requestApproval(ApprovalRequest(action: "作業フォルダに追加", target: "~/Desktop", reversibility: .irreversible))
            for event in events { continuation.yield(event) }
            if let failure { throw failure }
        }
    }
}
