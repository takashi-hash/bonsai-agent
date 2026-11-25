import Foundation
import Network
import PeerLink

@testable import AgentUI

/// The asking Mac (A) with its requests and their delivery, dialing the answering Mac of a
/// RequestBench (B) over channels in memory: each dial hands B's end to B's RequestServer. The
/// first `failing` dials fail, and the pauses between dials are only noted (with `waits`, they
/// also last an hour unless cut short).
@MainActor
final class AskingBench {
    let answering: RequestBench
    let conversations: ConversationList
    private(set) var client: RequestClient!
    /// A's main working folder: what it receives lands in its `received/`.
    let folder: URL
    let pauses = Pauses()
    var failing: Int

    /// - records, forgotten: what A kept from an earlier run.
    init(
        _ answering: RequestBench, records: [ConversationRecord] = [], forgotten: [ForgottenSession] = [], failing: Int = 0,
        waits: Bool = false
    ) throws {
        self.answering = answering
        self.failing = failing
        folder = answering.folder.appending(path: "mac-a")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        conversations = ConversationList(records: records)
        let endpoint = NWEndpoint.hostPort(host: "192.0.2.2", port: 52341)
        let dialer = PeerDialer(
            peers: { [answering] in [answering.answerer.asPeer] }, browse: { AsyncThrowingStream { $0.yield([endpoint]) } },
            connect: { [unowned self] _, _ in
                guard self.failing == 0 else {
                    self.failing -= 1
                    throw PeerLinkError.closed
                }
                let (answeringEnd, askingEnd) = InMemoryPeerChannel.pair(answering.answerer.key, answering.asker.key)
                answering.server.serve(answeringEnd, from: answering.asker.asPeer)
                return askingEnd
            })
        let pauses = pauses
        client = RequestClient(
            conversations: conversations, forgotten: ForgottenSessions(forgotten), shown: \.path, dialer: dialer, mainFolder: { [folder] in folder }
        ) { pause in
            await pauses.add(pause)
            if waits { try await Task.sleep(for: .seconds(3_600)) }
        }
    }

    /// A's requests, kept and delivered by its client.
    var requests: OutgoingRequests { client.requests }

    /// B as A paired it.
    var b: PairedPeer { answering.answerer.asPeer }

    /// A's session `id` as its record keeps it now.
    func session(_ id: UUID) -> AskingSession? {
        conversations.records.flatMap(\.asked).first { $0.id == id }
    }

    /// The pauses the client took between dials.
    actor Pauses {
        private(set) var all: [Duration] = []

        func add(_ pause: Duration) {
            all.append(pause)
        }
    }
}
