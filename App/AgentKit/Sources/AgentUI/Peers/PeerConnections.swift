import Foundation
import PeerLink

/// The connections of one side (RequestServer or RequestClient), at most one per paired Mac, and
/// what every one of them goes through: it is made over a channel with the side's session book,
/// takes the place of an older one with the same Mac, receives (files into the main working
/// folder's `received/`) until it ends, and leaves. What it does first and with what it receives
/// is the side's own.
@MainActor
final class PeerConnections {
    /// The sessions this side shares with the paired Macs, across their connections.
    let sessions = SessionBook()
    private let mainFolder: @MainActor () -> URL
    /// The connection each paired Mac is on now, by device id.
    private var current: [String: PeerConnection] = [:]

    /// - mainFolder: the main working folder (made if missing).
    init(mainFolder: @escaping @MainActor () -> URL) {
        self.mainFolder = mainFolder
    }

    /// The connection the Mac `deviceID` is on now.
    subscript(deviceID: String) -> PeerConnection? {
        current[deviceID]
    }

    /// Runs one connection with `peer` over `channel` until it ends: `start` first, then each
    /// message it receives to `take`, while `receiving` says so. A message out of order or outside
    /// the sessions, a file that broke the rules, or one `take` refuses ends it, and the Mac dials
    /// again or is dialed again.
    func run(
        _ channel: any PeerChannel, from peer: PairedPeer, start: (PeerConnection) async -> Void,
        receiving: () -> Bool = { true }, take: (PeerConnection.Received, PeerConnection) async throws -> Void
    ) async {
        guard let connection = try? PeerConnection(channel: channel, peer: peer, sessions: sessions) else { return channel.close() }
        current[peer.deviceID]?.close()
        current[peer.deviceID] = connection
        await start(connection)
        do {
            while receiving(), let received = try await connection.receive(savingFilesIn: ReceivedFolder(in: mainFolder())) {
                try await take(received, connection)
            }
        } catch {
            // The connection ends below.
        }
        connection.close()
        if current[peer.deviceID] === connection { current[peer.deviceID] = nil }
    }
}
