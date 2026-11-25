import AgentCore
import FileTools
import Foundation
import ToolKit

/// One request to a paired Mac from ask_agent (the Macs it offers are its MacMenu):
/// - the files the task names go along (TaskFiles);
/// - after untrusted text in the answer (a web page, another Mac's reply) or in a conversation in
///   peer mode (ToolCallContext.untrustedSource), the person is asked first, once per Mac in an
///   answer (like a refused card);
/// - the request shows as its card in place of the call (`AgentEvent.askedMac`), and the answer
///   gives the model up while it waits (ModelQueue.yielding), so the work in line runs meanwhile, a
///   request from that very Mac too; taking it back may wait, which the chat shows as 順番待ち;
/// - a reply comes back as the result (MacReport); the rest of the answer runs in peer mode from
///   then on (noted in its TurnRecord), as the conversation does from the next answer;
/// - an ending without a result (whichever reason: each one holds for the moment) is final for the
///   answer: the model asked the same Mac again and again in the evals (`peer.ask-failure`), so a
///   further ask to that Mac in the answer is refused without sending, as a refused card is not
///   shown again.
struct MacAsk {
    let asking: any MacAsking
    /// Where the task's paths are read and the person is asked.
    let workspace: FileWorkspace

    func ask(_ task: String, of mac: AskableMac) async throws -> String {
        guard let conversation = ToolCallContext.conversation?.id else { throw MacAskingError.notFromHere }
        let endedKey = "ended-mac:\(mac.id)"
        guard ToolCallContext.turn?.remembers(endedKey) != true else { throw TeamError.macEndedBefore(mac.handle) }
        let files = await TaskFiles.find(in: task, workspace: workspace, limit: asking.filesPerRequest)
        if ToolCallContext.untrustedSource != nil {
            let request = ApprovalRequest(
                action: "ほかの Mac に頼む", target: mac.name, detail: Self.detail(task, files: files.task.files), reversibility: .reversible)
            guard await workspace.approver.requestApprovalOnce(request, key: "refused-mac:\(mac.id)") else {
                throw TeamError.macRefused(mac.handle)
            }
        }
        let id = try await asking.send(task, as: files.task.text, files: files.task.files, to: mac, in: conversation)
        ToolEventRelay.pass(.askedMac(id: id, name: mac.name, task: task))
        let answer = try await ModelQueue.yielding(waiting: { ToolEventRelay.pass(.waitingForModel) }) {
            await asking.answer(to: id)
        }
        var received: [String] = []
        switch answer {
        case .result(_, let saved):
            ToolCallContext.turn?.noteUntrustedText(from: .otherMac)
            for file in saved { received.append(await workspace.shown(file)) }
        case .failure:
            ToolCallContext.turn?.remember(endedKey)
        case .stillRunning:
            break
        }
        return MacReport.forAgent(answer, from: mac.handle, files: received, notSent: files)
    }

    /// What the card shows under the Mac: the task, and the names of the files that would go.
    private static func detail(_ task: String, files: [URL]) -> String {
        files.isEmpty ? task : task + "\n添付: " + files.map(\.lastPathComponent).joined(separator: "、")
    }
}
