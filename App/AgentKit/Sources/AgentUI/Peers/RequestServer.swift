public import Foundation
public import PeerLink
public import ToolKit

/// Serves the session connections of the paired Macs (PeerService.sessions) for the requests this
/// Mac answers (`requests`). On each connection from a Mac:
/// - its sessions are opened again in the book with their request's id (after a restart the book is
///   empty: a late ack or cancel is then only dropped, and a request sent again comes as a copy,
///   which is left alone), and the latest message of each goes again with the same id (the other
///   side knows copies), so nothing sent while it was away is lost;
/// - then what it sends: a request is opened, with its `received/<short id>/` as its own folder,
///   unless that Mac already has PeerLimits.openRequests under way (refused as `busy`); a cancel and
///   an ack go to their request; anything else ends the connection.
/// A session's new message goes at once when its Mac is connected, and on its next connection
/// otherwise.
@MainActor
public final class RequestServer {
    /// The requests as conversations, with what the person does in them.
    public let requests: IncomingRequests

    private let mainFolder: @MainActor () -> URL
    private let sessions = SessionBook()
    /// The connection each paired Mac is on now, by device id.
    private var connections: [String: PeerConnection] = [:]
    /// Requests refused for the limit: no conversation keeps their failure, so it is kept here and
    /// sent again until acked (while the app runs).
    private var refusals: [SessionKey: PeerMessage] = [:]

    private struct SessionKey: Hashable {
        let deviceID: String
        let session: UUID
    }

    /// - mainFolder: the main working folder (made if missing): received files go to its
    ///   `received/<short session id>/`.
    /// - peers: the paired Macs (PeerService), with what the person chose for each.
    /// - timeout: how long the return card waits (seconds); shorter in tests.
    public init(
        conversations: ConversationList, runner: RequestRunner, changes: any ChangeUndoing & ChangeListing,
        mainFolder: @escaping @MainActor () -> URL, peers: @escaping @MainActor () -> [PairedPeer],
        timeout: TimeInterval = IncomingRequests.replyTimeout
    ) {
        requests = IncomingRequests(conversations: conversations, runner: runner, changes: changes, peers: peers, timeout: timeout)
        self.mainFolder = mainFolder
        requests.outgoing = { [weak self] session in self?.transmit(session) }
    }

    /// Serves one session connection of a paired Mac until it ends. Returns the task, so tests can
    /// wait for it.
    @discardableResult
    public func serve(_ channel: any PeerChannel, from peer: PairedPeer) -> Task<Void, Never> {
        Task {
            guard let connection = try? PeerConnection(channel: channel, peer: peer, sessions: sessions) else { return channel.close() }
            connections[peer.deviceID]?.close()
            connections[peer.deviceID] = connection
            let open = requests.sessions(from: peer.deviceID)
            for session in open { sessions.open(session.id, with: peer, kept: [session.requestID]) }
            await resend(open, to: connection)
            do {
                while let received = try await connection.receive(savingFilesWith: ReceivedFileWriter(folder: mainFolder())) {
                    try take(received, from: peer)
                }
            } catch {
                // A message out of order, from a session it does not share, or a file that broke
                // the rules: the connection ends, and the other Mac dials again.
            }
            connection.close()
            if connections[peer.deviceID] === connection { connections[peer.deviceID] = nil }
        }
    }

    private func take(_ received: PeerConnection.Received, from peer: PairedPeer) throws {
        // A copy is a request, cancel or ack already taken: nothing more to do with it.
        guard !received.isCopy else { return }
        let session = received.session
        switch received.message.body {
        case .request(let text):
            guard requests.underWay(from: peer.deviceID) < PeerLimits.openRequests else {
                return turnAway(session, from: peer.deviceID, files: received.files)
            }
            let paths = received.files.map { ReceivedFileWriter.path(of: $0, session: session) }
            // Spelled as the file tools spell paths (FileAccess.workingFolders), so they compare.
            let folder = ReceivedFileWriter(folder: mainFolder().standardizedFileURL.resolvingSymlinksInPath()).folder(for: session)
            requests.open(text, files: paths, folder: folder, request: received.message.id, session: session, from: peer)
        case .cancel:
            requests.cancel(session, from: peer.deviceID)
        case .ack(let id):
            let key = SessionKey(deviceID: peer.deviceID, session: session)
            if refusals[key]?.id == id { refusals[key] = nil }
            requests.acknowledge(id, in: session, from: peer.deviceID)
        case .progress, .result, .failure:
            throw PeerLinkError.malformedMessage("依頼を受ける側には来ないメッセージです")
        }
    }

    /// Refuses a request over the limit as `busy`; its files go, as nobody will look at them.
    private func turnAway(_ session: UUID, from deviceID: String, files: [URL]) {
        for file in files { try? FileManager.default.removeItem(at: file) }
        let failure = PeerMessage(.failure(.busy))
        refusals[SessionKey(deviceID: deviceID, session: session)] = failure
        if let connection = connections[deviceID] { Task { try? await connection.send(failure, in: session) } }
    }

    /// Sends a session's new message now when its Mac is connected. A send that fails ends the
    /// connection (PeerConnection), and so does its serving.
    private func transmit(_ session: PeerSession) {
        guard let outgoing = session.outgoing, let connection = connections[session.peerID] else { return }
        Task { try? await Self.send(outgoing, in: session.id, over: connection) }
    }

    private func resend(_ open: [PeerSession], to connection: PeerConnection) async {
        for session in open {
            guard let outgoing = session.outgoing else { continue }
            try? await Self.send(outgoing, in: session.id, over: connection)
        }
        for (key, failure) in refusals where key.deviceID == connection.peer.deviceID {
            try? await connection.send(failure, in: key.session)
        }
    }

    /// Sends the files that are still there (one moved to the Trash or removed meanwhile is left out).
    private static func send(_ outgoing: PeerSession.Outgoing, in session: UUID, over connection: PeerConnection) async throws {
        let files = outgoing.files.filter { FileManager.default.fileExists(atPath: $0.path) }
        try await connection.send(outgoing.message, in: session, files: files)
    }
}
