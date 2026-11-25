public import Foundation
public import PeerLink
public import ToolKit

/// Serves the session connections of the paired Macs (PeerService.sessions) for the requests this
/// Mac answers (`requests`). On each connection from a Mac (PeerConnections):
/// - its sessions are opened again in the book with their request's id (after a restart the book is
///   empty: a late ack or cancel is then only dropped, and a request sent again comes as a copy,
///   which is left alone), and the latest message of each goes again with the same id (the other
///   side knows copies), so nothing sent while it was away is lost;
/// - then what it sends: a request is opened, with its `received/<short id>/` as its own folder,
///   unless that Mac already has `openRequests` under way (refused as `busy`); a cancel and an ack
///   go to their request; anything else ends the connection.
/// A session's new message goes at once when its Mac is connected, and on its next connection
/// otherwise.
@MainActor
public final class RequestServer {
    /// Requests from one Mac that this Mac takes on at once (running, or waiting for its person's
    /// answer). More are refused (`FailureReason.busy`), so one Mac cannot queue up work that holds
    /// the model for hours.
    static let openRequests = 3

    /// The requests as conversations, with what the person does in them.
    public let requests: IncomingRequests

    private let mainFolder: @MainActor () -> URL
    private let connections: PeerConnections
    /// Requests refused for the limit: no conversation keeps their failure, so it is kept here and
    /// sent again until acked (while the app runs).
    private var refusals: [SessionKey: PeerMessage] = [:]

    private struct SessionKey: Hashable {
        let deviceID: String
        let session: UUID
    }

    /// - approvals: where the runs' cards are decided (and the notices of those approved without
    ///   asking kept for their transcripts).
    /// - mainFolder: the main working folder (made if missing): received files go to its
    ///   `received/<short session id>/`.
    /// - returnsWithoutConfirmation: the paired Macs (device ids) whose answers go back without
    ///   confirmation (PeerService).
    public convenience init(
        conversations: ConversationList, runner: RequestRunner, changes: any ChangeUndoing & ChangeListing, approvals: ApprovalCenter,
        mainFolder: @escaping @MainActor () -> URL, returnsWithoutConfirmation: @escaping @MainActor () -> Set<String>
    ) {
        self.init(
            conversations: conversations, runner: runner, changes: changes, approvals: approvals, mainFolder: mainFolder,
            returnsWithoutConfirmation: returnsWithoutConfirmation, timeout: IncomingRequests.replyTimeout)
    }

    /// - timeout: how long the return card waits (seconds); shorter in tests.
    init(
        conversations: ConversationList, runner: RequestRunner, changes: any ChangeUndoing & ChangeListing, approvals: ApprovalCenter,
        mainFolder: @escaping @MainActor () -> URL, returnsWithoutConfirmation: @escaping @MainActor () -> Set<String>,
        timeout: TimeInterval
    ) {
        let connections = PeerConnections(mainFolder: mainFolder)
        requests = IncomingRequests(
            conversations: conversations, runner: runner, changes: changes, approvals: approvals,
            returnsWithoutConfirmation: returnsWithoutConfirmation, timeout: timeout
        ) { Self.transmit($0, over: connections) }
        self.mainFolder = mainFolder
        self.connections = connections
    }

    /// Serves one session connection of a paired Mac until it ends. Returns the task, so tests can
    /// wait for it.
    @discardableResult
    public func serve(_ channel: any PeerChannel, from peer: PairedPeer) -> Task<Void, Never> {
        Task {
            await connections.run(
                channel, from: peer,
                start: { connection in
                    let open = requests.sessions(from: peer.deviceID)
                    for session in open { connections.sessions.open(session.id, with: peer, kept: [session.requestID]) }
                    await resend(open, to: connection)
                },
                take: { received, _ in try take(received, from: peer) })
        }
    }

    private func take(_ received: PeerConnection.Received, from peer: PairedPeer) throws {
        // A copy is a request, cancel or ack already taken: nothing more to do with it.
        guard !received.isCopy else { return }
        let session = received.session
        switch received.message.body {
        case .request(let text):
            guard requests.underWay(from: peer.deviceID) < Self.openRequests else {
                return turnAway(session, from: peer.deviceID, files: received.files)
            }
            let paths = received.files.map { ReceivedFolder.path(of: $0, session: session) }
            // Spelled as the file tools spell paths (FileAccess.workingFolders), so they compare.
            let folder = ReceivedFolder(in: mainFolder().standardizedFileURL.resolvingSymlinksInPath()).folder(for: session)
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
    private static func transmit(_ session: PeerSession, over connections: PeerConnections) {
        guard let outgoing = session.outgoing, let connection = connections[session.peerID] else { return }
        Task { try? await connection.send(outgoing, in: session.id) }
    }

    private func resend(_ open: [PeerSession], to connection: PeerConnection) async {
        for session in open {
            guard let outgoing = session.outgoing else { continue }
            try? await connection.send(outgoing, in: session.id)
        }
        for (key, failure) in refusals where key.deviceID == connection.peer.deviceID {
            try? await connection.send(failure, in: key.session)
        }
    }
}
