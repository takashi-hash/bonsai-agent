public import Foundation
public import PeerLink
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
    /// Where each open session's ending goes once it comes (`endings(of:)`), by session id.
    private var waiting: [UUID: [AsyncStream<AskingSession.Ending>.Continuation]] = [:]

    /// - peers: the paired Macs requests may go to (PeerService.peersToAsk).
    public convenience init(requests: OutgoingRequests, peers: @escaping @MainActor () -> [PairedPeer]) {
        self.init(requests: requests, peers: peers, wait: MacAnswer.longestWait)
    }

    /// - wait: how long `answer` waits; short in tests.
    init(requests: OutgoingRequests, peers: @escaping @MainActor () -> [PairedPeer], wait: Duration) {
        self.requests = requests
        self.peers = peers
        self.wait = wait
        requests.onEnded = { [weak self] id, ending in self?.ended(id, with: ending) }
    }

    public nonisolated var filesPerRequest: Int { PeerLimits.filesPerMessage }

    /// Each Mac by the handle the person uses for it in the composer (PeerHandle).
    public func macs() -> [AskableMac] {
        PeerHandle.handles(for: peers()).map { AskableMac(id: $0.peer.deviceID, handle: $0.text, name: $0.peer.name) }
    }

    public func send(_ task: String, as text: String, files: [URL], to mac: AskableMac, in conversation: UUID) throws -> UUID {
        guard requests.canAsk(from: conversation) else { throw MacAskingError.notFromHere }
        guard let peer = peers().first(where: { $0.deviceID == mac.id }) else { throw MacAskingError.notAskable(mac.handle) }
        return requests.ask(task, sending: text, files: files, to: peer, in: conversation, agentHandle: mac.handle).id
    }

    public func answer(to id: UUID) async -> MacAnswer {
        guard let ending = await endings(of: id).first(within: wait) else {
            // Nobody waits for it any more (the wait ran out, or the answer was stopped): how it
            // ends is told before the next message instead (UnheardNotes).
            for waiter in waiting.removeValue(forKey: id) ?? [] { waiter.finish() }
            return .stillRunning
        }
        requests.heard(id)
        return switch ending {
        case .result(let text, let files): .result(text, files: files)
        case .failure(let reason): .failure(MacAnswer.Failure(reason))
        }
    }

    /// The ending of session `id`: at once when it has ended, otherwise once it does. The stream
    /// finishes without one when the session is not here, or its conversation is removed first.
    private func endings(of id: UUID) -> AsyncStream<AskingSession.Ending> {
        let (stream, continuation) = AsyncStream.makeStream(of: AskingSession.Ending.self)
        switch requests.session(id)?.state {
        case .ended(let ending)?:
            continuation.yield(ending)
            continuation.finish()
        case nil:
            continuation.finish()
        case .sending?, .progressing?:
            waiting[id, default: []].append(continuation)
        }
        return stream
    }

    /// Session `id` is over (OutgoingRequests.onEnded): its ending goes to the answers that wait for
    /// it, or, when its conversation was removed first, they stop waiting without one.
    private func ended(_ id: UUID, with ending: AskingSession.Ending?) {
        for waiter in waiting.removeValue(forKey: id) ?? [] {
            if let ending { waiter.yield(ending) }
            waiter.finish()
        }
    }
}
