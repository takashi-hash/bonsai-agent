import DocumentFixtures
import Foundation
import PeerLink
import Synchronization
import ToolKit

/// Stands in for the paired Macs a scenario declares (Scenario.macs), for the agent's ask_agent, as
/// the app's AgentAsking does for the real ones: every Mac can be asked, and each request is
/// answered at once with the first reply of that Mac that fits the task (ScriptedMac.reply). The
/// files of a reply land where the app saves what comes back, the main working folder's
/// `received/<short id>/` (ReceivedFileWriter), so the agent reads them as it would there. Every
/// request is kept for the turn's trace: which Mac got what, which files went, whether a reply came.
final class ScriptedMacs: MacAsking {
    let filesPerRequest = PeerLimits.filesPerMessage

    private struct Sent {
        let id: UUID
        let mac: ScriptedMac
        let task: String
        var trace: TurnTrace.MacRequest
    }

    private let scripted: [ScriptedMac]
    /// Where the main working folder is now: the received files go there.
    private let folders: any WorkingFolders
    private let sent = Mutex<[Sent]>([])

    init(_ macs: [ScriptedMac], folders: any WorkingFolders) {
        scripted = macs
        self.folders = folders
    }

    /// Every request sent so far, oldest first.
    var requests: [TurnTrace.MacRequest] {
        sent.withLock { $0.map(\.trace) }
    }

    func macs() -> [AskableMac] {
        scripted.map { AskableMac(id: $0.handle, handle: $0.handle, name: $0.name) }
    }

    func send(_ task: String, as text: String, files: [URL], to mac: AskableMac, in conversation: UUID) throws -> UUID {
        guard let scripted = scripted.first(where: { $0.handle == mac.id }) else { throw MacAskingError.notAskable(mac.handle) }
        let id = UUID()
        let trace = TurnTrace.MacRequest(mac: scripted.name, text: text, files: files.map(\.lastPathComponent))
        sent.withLock { $0.append(Sent(id: id, mac: scripted, task: task, trace: trace)) }
        return id
    }

    func answer(to id: UUID) async -> MacAnswer {
        guard let request = sent.withLock({ sent in sent.first { $0.id == id } }), let reply = request.mac.reply(to: request.task) else {
            return .failure(.failed)
        }
        if let failure = reply.failure { return .failure(failure) }
        guard let main = await folders.current().first else { return .failure(.failed) }
        let folder = ReceivedFileWriter(folder: main).folder(for: id)
        var saved: [URL] = []
        for file in reply.files ?? [] {
            let url = folder.appending(path: file.name)
            do { try DocumentFixtures.write(file.text, as: .text, to: url) } catch { return .failure(.failed) }
            saved.append(url)
        }
        sent.withLock { sent in
            if let index = sent.firstIndex(where: { $0.id == id }) { sent[index].trace.replied = true }
        }
        return .result(reply.text ?? "", files: saved)
    }
}
