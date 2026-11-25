public import Foundation
public import PeerLink

/// Delivers this Mac's requests to the paired Macs (`requests`, made here so that every new message
/// of theirs comes here from the start): keeps one session connection to each Mac with requests
/// waiting for it, dialing it (PeerDialer) and, while it cannot reach it or the connection ends,
/// dialing again after a pause that doubles from 10 seconds to 2 minutes (a new request, or
/// 「ほかの Mac とつなぐ」 turned on, does not wait for the pause).
/// On each connection (PeerConnections):
/// - every session with that Mac is opened in the book with the ending kept from it, so a copy of
///   that ending is known (after a restart the book starts empty), and so is every forgotten one
///   (its conversation was removed), whose answer is then acked and dropped with its files;
/// - what waits to go is sent: a request until the other Mac says anything about it, a cancel once;
/// - what comes back is applied: where the request stands, and its ending, which is acked once kept
///   (again for each copy, as an ack may have been lost; the files of an ending nobody takes go).
/// Received files go to the main working folder's `received/<short session id>/`.
@MainActor
public final class RequestClient {
    static let firstPause: Duration = .seconds(10)
    static let longestPause: Duration = .seconds(120)

    /// The requests this Mac sent, kept in the conversations they were asked from.
    public let requests: OutgoingRequests
    private let dialer: PeerDialer
    private let pause: @Sendable (Duration) async throws -> Void
    private let connections: PeerConnections
    /// The loop that keeps each Mac connected while it has requests waiting.
    private var loops: [String: Task<Void, Never>] = [:]
    /// The pause each loop is in, cut short when a new request comes.
    private var pauses: [String: Task<Void, Never>] = [:]

    /// - conversations: where the requests are kept, each in the conversation it was asked from.
    /// - forgotten: the requests of removed conversations that may still be answered.
    /// - shown: how the model reads the path of a file that came back (the tools' own rule).
    /// - mainFolder: the main working folder (made if missing).
    public convenience init(
        conversations: ConversationList, forgotten: ForgottenSessions, shown: @escaping @MainActor (URL) -> String, dialer: PeerDialer,
        mainFolder: @escaping @MainActor () -> URL
    ) {
        self.init(conversations: conversations, forgotten: forgotten, shown: shown, dialer: dialer, mainFolder: mainFolder) {
            try await Task.sleep(for: $0)
        }
    }

    /// - pause: waits between dials; instant in tests.
    init(
        conversations: ConversationList, forgotten: ForgottenSessions, shown: @escaping @MainActor (URL) -> String, dialer: PeerDialer,
        mainFolder: @escaping @MainActor () -> URL, pause: @escaping @Sendable (Duration) async throws -> Void
    ) {
        // The requests' new messages come to this client, which is set once it is made.
        weak var client: RequestClient?
        requests = OutgoingRequests(conversations: conversations, forgotten: forgotten, shown: shown) { client?.transmit($0) }
        self.dialer = dialer
        self.pause = pause
        connections = PeerConnections(mainFolder: mainFolder)
        client = self
    }

    /// At launch: connects to the Macs that the requests left by the last run wait for.
    public func start() {
        for deviceID in requests.waitingPeers { keepConnected(deviceID) }
    }

    /// Dials every Mac that requests wait for now, instead of after the pause: the switch was turned on.
    public func dialNow() {
        for pausing in pauses.values { pausing.cancel() }
    }

    /// A session's new message goes now when its Mac is connected; otherwise the Mac is dialed.
    private func transmit(_ session: AskingSession) {
        if let connection = connections[session.peerID] {
            Task { await send(session, over: connection) }
        } else {
            keepConnected(session.peerID)
        }
    }

    private func keepConnected(_ deviceID: String) {
        guard loops[deviceID] == nil else {
            pauses[deviceID]?.cancel()
            return
        }
        loops[deviceID] = Task {
            await stayConnected(deviceID)
            loops[deviceID] = nil
        }
    }

    private func stayConnected(_ deviceID: String) async {
        var wait = Self.firstPause
        while requests.hasOpen(with: deviceID) {
            if let dialed = try? await dialer.dial(deviceID) {
                await serve(dialed.channel, from: dialed.peer)
                wait = Self.firstPause
            }
            guard requests.hasOpen(with: deviceID) else { return }
            let pausing = Task { [pause, wait] in _ = try? await pause(wait) }
            pauses[deviceID] = pausing
            await pausing.value
            pauses[deviceID] = nil
            wait = min(wait * 2, Self.longestPause)
        }
    }

    /// Runs one connection until it ends, or until nothing waits for that Mac any more.
    private func serve(_ channel: any PeerChannel, from peer: PairedPeer) async {
        await connections.run(
            channel, from: peer,
            start: { connection in
                let known = requests.sessions(with: peer.deviceID)
                for session in known { connections.sessions.open(session.id, with: peer, kept: session.endingID.map { [$0] } ?? []) }
                for forgotten in requests.forgotten.ids(with: peer.deviceID) { connections.sessions.open(forgotten, with: peer) }
                for session in known where session.outgoing != nil { await send(session, over: connection) }
            },
            receiving: { requests.hasOpen(with: peer.deviceID) },
            take: { received, connection in try await take(received, over: connection) })
    }

    private func take(_ received: PeerConnection.Received, over connection: PeerConnection) async throws {
        let session = received.session
        let deviceID = connection.peer.deviceID
        switch received.message.body {
        case .progress(let state):
            if !received.isCopy { requests.progressed(session, to: state, from: deviceID) }
        case .result(let text):
            let ending = AskingSession.Ending.result(text: text, files: received.files)
            if received.isCopy || !requests.end(session, with: ending, id: received.message.id, from: deviceID) {
                for file in received.files { try? FileManager.default.removeItem(at: file) }
            }
            try await acknowledge(received, over: connection)
        case .failure(let reason):
            if !received.isCopy { _ = requests.end(session, with: .failure(reason), id: received.message.id, from: deviceID) }
            try await acknowledge(received, over: connection)
        case .request, .cancel, .ack:
            throw PeerLinkError.malformedMessage("依頼する側には来ないメッセージです")
        }
    }

    /// Acks an ending: the other Mac stops sending it, and a forgotten session needs nothing more.
    private func acknowledge(_ received: PeerConnection.Received, over connection: PeerConnection) async throws {
        try await connection.send(PeerMessage(.ack(received.message.id)), in: received.session)
        requests.forgotten.acked(received.session, from: connection.peer.deviceID)
    }

    /// Sends the session's waiting message with the files that are still there. A send that fails
    /// ends the connection (PeerConnection), and the message goes again on the next one.
    private func send(_ session: AskingSession, over connection: PeerConnection) async {
        guard let outgoing = session.outgoing else { return }
        guard (try? await connection.send(outgoing, in: session.id)) != nil else { return }
        if outgoing.message.body == .cancel { requests.cancelSent(session.id) }
    }
}
