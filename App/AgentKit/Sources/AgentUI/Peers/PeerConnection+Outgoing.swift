import Foundation
import PeerLink

extension PeerConnection {
    /// Sends a session's waiting message with the files that are still there (one moved to the
    /// Trash or removed meanwhile is left out).
    func send(_ outgoing: PendingMessage, in session: UUID) async throws {
        try await send(outgoing.message, in: session, files: outgoing.files.filter { FileManager.default.fileExists(atPath: $0.path) })
    }
}
