import Foundation
import PeerLink

/// A message a session sends again until the other side has it, with the files that go with it (a
/// request's on the asking side, a result's on the answering side). Kept in the session's record
/// (PeerSession, AskingSession), so it goes again after a restart too.
struct PendingMessage: Codable, Equatable, Sendable {
    let message: PeerMessage
    let files: [URL]
}
