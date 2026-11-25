import AgentCore
import DocumentFixtures
import Foundation
import PeerLink
import Synchronization
import ToolKit

/// Stands in for the paired Macs a scenario declares (Scenario.macs), for the agent's ask_agent, as
/// the app's AgentAsking does for the real ones: every Mac can be asked, and each request is
/// answered at once with the first reply of that Mac whose `when` the text it received contains
/// (spaces and case ignored), or that has none. The files of a reply land where the app saves what
/// comes back, the main working folder's `received/<short id>/` (ReceivedFolder), so the agent reads
/// them as it would there. A reply with `stillRunning` ends the wait without its answer, which comes
/// in after the turn and is told in front of the next message (`lateNotes`), as the app's
/// OutgoingRequests tells it. Every request is kept for the turn's trace: which Mac got what, which
/// files went, whether a reply came.
final class ScriptedMacs: MacAsking {
    let filesPerRequest = PeerLimits.filesPerMessage

    private struct Sent {
        let id: UUID
        /// Which of the scenario's Macs got it.
        let mac: Int
        var trace: TurnTrace.MacRequest
        /// The reply that comes in after the turn (one with `stillRunning`), until it has.
        var late: MacReply?
    }

    private let scripted: [ScriptedMac]
    /// Each Mac's handle (MacHandle, in the order the scenario lists them), which stands for its device id too.
    private let handles: [String]
    /// Where the main working folder is now: the received files go there.
    private let folders: any WorkingFolders
    private let sent = Mutex<[Sent]>([])

    init(_ macs: [ScriptedMac], folders: any WorkingFolders) {
        scripted = macs
        handles = MacHandle.handles(for: macs.map(\.name))
        self.folders = folders
    }

    /// Every request sent so far, oldest first.
    var requests: [TurnTrace.MacRequest] {
        sent.withLock { $0.map(\.trace) }
    }

    func macs() -> [AskableMac] {
        zip(scripted, handles).map { AskableMac(id: $1, handle: $1, name: $0.name) }
    }

    func send(_ task: String, as text: String, files: [URL], to mac: AskableMac, in conversation: UUID) throws -> UUID {
        guard let index = handles.firstIndex(of: mac.id) else { throw MacAskingError.notAskable(mac.handle) }
        let id = UUID()
        let trace = TurnTrace.MacRequest(mac: scripted[index].name, text: text, files: files.map(\.lastPathComponent))
        sent.withLock { $0.append(Sent(id: id, mac: index, trace: trace)) }
        return id
    }

    func answer(to id: UUID) async -> MacAnswer {
        guard let request = sent.withLock({ sent in sent.first { $0.id == id } }), let reply = reply(of: request) else {
            return .failure(.failed)
        }
        guard reply.stillRunning != true else {
            update(id) { $0.late = reply }
            return .stillRunning
        }
        return await finish(id, by: reply)
    }

    /// The answers that came in after the turn (replies with `stillRunning`), as the notes the model
    /// hears in front of the next message: how each request ended, the Mac named by its handle as
    /// the agent asked it. The note that it was sent is left out, as the app leaves it out for a
    /// request the agent sent (it knows it asked).
    /// - shown: how the model reads a received file's path.
    func lateNotes(shown: (URL) async -> String) async -> [String] {
        let late = sent.withLock { sent in
            let late = sent.filter { $0.late != nil }
            for index in sent.indices { sent[index].late = nil }
            return late
        }
        var notes: [String] = []
        for request in late {
            guard let reply = request.late else { continue }
            let ending: AskingNote.Ending
            switch await finish(request.id, by: reply) {
            case .result(let text, let files):
                var paths: [String] = []
                for file in files { paths.append(await shown(file)) }
                ending = .result(reply: text, files: paths)
            case .failure(let reason):
                ending = .failure(reason)
            case .stillRunning:
                continue
            }
            notes += AskingNote.inOrder(to: handles[request.mac], task: request.trace.text, ending: ending).dropFirst()
        }
        return notes
    }

    /// The first reply of the Mac that fits the text it received.
    private func reply(of request: Sent) -> MacReply? {
        scripted[request.mac].replies.first { reply in reply.when.map { TextMatch.contains(request.trace.text, $0) } ?? true }
    }

    /// The reply's failure, or its text with its files saved where the app saves them (the request
    /// then counts as replied).
    private func finish(_ id: UUID, by reply: MacReply) async -> MacAnswer {
        if let failure = reply.failure { return .failure(failure) }
        guard let main = await folders.current().first else { return .failure(.failed) }
        let folder = ReceivedFolder(in: main).folder(for: id)
        var saved: [URL] = []
        for file in reply.files ?? [] {
            let url = folder.appending(path: file.name)
            do { try DocumentFixtures.write(file.text, as: .text, to: url) } catch { return .failure(.failed) }
            saved.append(url)
        }
        update(id) { $0.trace.replied = true }
        return .result(reply.text ?? "", files: saved)
    }

    private func update(_ id: UUID, _ change: (inout Sent) -> Void) {
        sent.withLock { sent in
            if let index = sent.firstIndex(where: { $0.id == id }) { change(&sent[index]) }
        }
    }
}
