import AgentCore
import FileTools
import Foundation
import ToolKit

/// The paired Macs as ask_agent offers them beside the children, and one request to one of them:
/// - the menu: one line per Mac askable when the conversation started (its prelude is made with
///   them, so a change in the pairings makes a new one: PreludeKey covers the tool descriptions);
/// - a name is looked up among the Macs askable now (MacNames); one the menu offered that cannot
///   be asked any more is said so;
/// - the files the task names go along (TaskFiles); the menu's last line says how to name them;
/// - after untrusted text in the answer (a web page, another Mac's reply) or in a conversation in
///   peer mode, the person is asked first, once per Mac in an answer (like a refused card);
/// - the request shows as its card in place of the call (`AgentEvent.askedMac`), and the answer
///   gives the model up while it waits (ModelQueue.yielding), so the work in line runs meanwhile, a
///   request from that very Mac too; taking it back may wait, which the chat shows as 順番待ち;
/// - a reply comes back as the result (MacReport); the rest of the answer runs in peer mode from
///   then on (noted in its TurnRecord), as the conversation does from the next answer.
struct MacAsk {
    /// The Macs the menu lists: those askable when the conversation started.
    let listed: [AskableMac]
    let asking: any MacAsking
    /// Where the task's paths are read and the person is asked.
    let workspace: FileWorkspace

    /// What the model reads of a Mac in ask_agent's menu.
    static let menuLine = "ほかの Mac のエージェント。その Mac にあるファイルを使うとき"
    /// The last line of ask_agent's description when a Mac is listed: how to write a path so its
    /// file goes along (TaskFiles finds no path run into other words, "見積.txtを"), and that it does.
    /// The model read the file and pasted its text into the task instead, and wrote the path into
    /// other words; in the evals (`peer.ask-with-file`) the file went 4 times in 6 without this
    /// line, 2 in 8 with like words in the task's description instead, and 8 in 8 with this one.
    static let filesNote = "ほかの Mac に見せるこちらのファイルは、中身を写さず task にパスを「」で囲んで書く（ファイルが送られる）"

    var menu: [(name: String, description: String)] {
        listed.map { ($0.handle, Self.menuLine) }
    }

    /// The Mac `name` means among the Macs askable now; nil when it means none of them.
    /// - Throws: MacAskingError.notAskable for one the menu offered that cannot be asked now.
    func find(_ name: String, among now: [AskableMac]) throws -> AskableMac? {
        if let mac = MacNames.find(name, among: now) { return mac }
        if let gone = MacNames.find(name, among: listed) { throw MacAskingError.notAskable(gone.handle) }
        return nil
    }

    func ask(_ task: String, of mac: AskableMac) async throws -> String {
        guard let conversation = ToolCallContext.conversation?.id else { throw MacAskingError.notFromHere }
        let turn = ToolCallContext.turn
        let files = await TaskFiles.find(in: task, workspace: workspace, limit: asking.filesPerRequest)
        if ToolCallContext.peerMode || turn?.sawUntrustedText == true {
            let request = ApprovalRequest(action: "ほかの Mac に頼む", target: mac.name, detail: Self.detail(task, files: files.task.files))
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
        if case .result(_, let saved) = answer {
            turn?.noteUntrustedText(from: .otherMac)
            for file in saved { received.append(await workspace.shown(file)) }
        }
        return MacReport.forAgent(answer, from: mac.handle, files: received, notSent: files)
    }

    /// What the card shows under the Mac: the task, and the names of the files that would go.
    private static func detail(_ task: String, files: [URL]) -> String {
        files.isEmpty ? task : task + "\n添付: " + files.map(\.lastPathComponent).joined(separator: "、")
    }
}
