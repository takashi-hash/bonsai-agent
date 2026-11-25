import AgentCore
import Foundation

@testable import AgentUI
@testable import PeerLink

/// The answering Mac (B) with its RequestServer and a scripted model, and the asking Mac (A) at the
/// other end of channels in memory, dialing as often as a test likes. B's main working folder is a
/// temporary one; A's files go out from its `outbox/` and what A receives lands in its `inbox/`.
@MainActor
final class RequestBench {
    let asker: TestMac
    let answerer: TestMac
    let folder: URL
    let conversations: ConversationList
    let changes: FakeUndoer
    /// The model queue B's runs wait in; a test may hold it to keep them waiting.
    let queue = ModelQueue()
    /// What B's model was sent, and the work's context it was sent in.
    let sent = SentMessages()
    let seen = SeenContexts()
    private(set) var server: RequestServer!
    /// A's sessions, kept across its connections as its app keeps them (a new book is A restarted).
    var askerSessions = SessionBook()

    /// - changed: files B's run leaves made (written into B's folder first).
    /// - returnsAtOnce: whether B's person chose to have A's requests go back without confirmation.
    /// - timeout: how long B's return card waits (seconds).
    /// - approvals: where B's runs' cards are decided (the scripted model asks there when it `asks`).
    /// - records: what B kept from an earlier run, made for A as B paired it.
    init(
        _ conversation: ScriptedConversation, changed: [String] = [], returnsAtOnce: Bool = false, timeout: TimeInterval = 60,
        approvals: ApprovalCenter = ApprovalCenter(), records: (_ asker: PairedPeer) -> [ConversationRecord] = { _ in [] }
    ) throws {
        asker = try TestMac("Mac A")
        answerer = try TestMac("Mac B")
        let folder = FileManager.default.temporaryDirectory.appending(path: "requests-test-\(UUID().uuidString)")
        self.folder = folder
        let made = try changed.map { name in
            let file = folder.appending(path: name)
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(name.utf8).write(to: file)
            return file
        }
        try FileManager.default.createDirectory(at: folder.appending(path: "inbox"), withIntermediateDirectories: true)
        conversations = ConversationList(records: records(asker.asPeer))
        changes = FakeUndoer(files: made)
        var scripted = conversation
        scripted.received = sent
        scripted.seen = seen
        let returning: Set<String> = returnsAtOnce ? [asker.asPeer.deviceID] : []
        server = RequestServer(
            conversations: conversations, runner: RequestRunner(queue: queue) { [scripted] in scripted }, changes: changes,
            approvals: approvals, mainFolder: { folder }, returnsWithoutConfirmation: { returning }, timeout: timeout)
    }

    deinit {
        try? FileManager.default.removeItem(at: folder)
    }

    /// The request conversations, in the order they came.
    var requests: [ConversationRecord] {
        conversations.records.filter(\.isRequest)
    }

    /// A dials B: B serves the connection, and A holds the other end.
    func connect() throws -> PeerConnection {
        let (answering, asking) = InMemoryPeerChannel.pair(answerer.key, asker.key)
        server.serve(answering, from: asker.asPeer)
        return try PeerConnection(channel: asking, peer: answerer.asPeer, sessions: askerSessions)
    }

    /// A file of A's to attach.
    func outbox(_ name: String, _ text: String) throws -> URL {
        let file = folder.appending(path: "outbox/\(name)")
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: file)
        return file
    }

    /// The next message A receives from B, with its files saved in A's inbox.
    func next(_ connection: PeerConnection) async throws -> PeerConnection.Received? {
        try await connection.receive(savingFilesWith: ReceivedFileWriter(ReceivedFolder(in: folder.appending(path: "inbox")), reserve: 0))
    }

    /// A request conversation as B keeps it, for what an earlier run left.
    /// - request: the id of the request A sent.
    /// - files: what goes with `outgoing`.
    static func request(
        _ session: UUID, from peer: PairedPeer, _ state: PeerSession.State, request: UUID = UUID(), outgoing: PeerMessage? = nil,
        files: [URL] = []
    ) -> ConversationRecord {
        var transcript = ChatTranscript()
        transcript.addRequest("まとめて", from: peer.name, files: [])
        return ConversationRecord(
            transcript: transcript,
            peer: PeerSession(
                peerID: peer.deviceID, peerName: peer.name, id: session, requestID: request, state: state,
                outgoing: outgoing.map { .init(message: $0, files: files) }))
    }
}
