public import Foundation
import PeerLink
public import ToolKit

/// The agent's way to ask the paired Macs (ask_agent, through MacAsking): the same requests,
/// sessions and cards as the person's "@mac:…" (PeerAsking), kept in the conversation the answer
/// runs in (OutgoingRequests), marked as the agent's. The model knows it asked, so it is never told
/// so; an answer it got as the tool's result is not told again either. One that is not over within
/// the wait, or whose wait was stopped, goes on, and how it ends is told in front of the person's
/// next message (UnheardNotes). The card itself reaches the chat from the tool (AgentEvent.askedMac):
/// the chat writes its transcript over the record's, so only it may add the row. A conversation
/// that answers another Mac's request never asks (its agent has no Macs; this refuses as well).
@MainActor
public final class AgentAsking: MacAsking {
    private let requests: OutgoingRequests
    private let peers: @MainActor () -> [PairedPeer]
    private let wait: Duration

    /// - peers: the paired Macs requests may go to (PeerService.peersToAsk).
    public convenience init(requests: OutgoingRequests, peers: @escaping @MainActor () -> [PairedPeer]) {
        self.init(requests: requests, peers: peers, wait: MacAnswer.longestWait)
    }

    /// - wait: how long `answer` waits; short in tests.
    init(requests: OutgoingRequests, peers: @escaping @MainActor () -> [PairedPeer], wait: Duration) {
        self.requests = requests
        self.peers = peers
        self.wait = wait
    }

    public nonisolated var filesPerRequest: Int { PeerLimits.filesPerMessage }

    /// Each Mac by the handle the person uses for it in the composer (PeerHandle).
    public func macs() -> [AskableMac] {
        PeerHandle.handles(for: peers()).map { AskableMac(id: $0.peer.deviceID, handle: $0.text, name: $0.peer.name) }
    }

    public func send(_ task: String, as text: String, files: [URL], to mac: AskableMac, in conversation: UUID) throws -> UUID {
        guard requests.canAsk(from: conversation) else { throw MacAskingError.notFromHere }
        guard let peer = peers().first(where: { $0.deviceID == mac.id }) else { throw MacAskingError.notAskable(mac.handle) }
        return requests.ask(task, sending: text, files: files, to: peer, in: conversation, byAgent: true).id
    }

    public func answer(to id: UUID) async -> MacAnswer {
        let endings = requests.ending(of: id)
        let ending = await withTaskGroup(of: AskingSession.Ending?.self) { [wait] group in
            group.addTask {
                for await ending in endings { return ending }
                return nil
            }
            group.addTask {
                try? await Task.sleep(for: wait)
                return nil
            }
            defer { group.cancelAll() }
            return await group.next() ?? nil
        }
        guard let ending else { return .stillRunning }
        requests.heard(id)
        return switch ending {
        case .result(let text, let files): .result(text, files: files)
        case .failure(let reason): .failure(MacAnswer.Failure(reason))
        }
    }
}
