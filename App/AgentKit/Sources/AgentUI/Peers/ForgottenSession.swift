public import Foundation

/// A request whose conversation was removed while the other Mac might still answer it
/// (OutgoingRequests.forget). Kept apart from the records, and saved by the app, because the other
/// Mac sends its answer again on every connection until it is acked, also after this Mac restarted:
/// a session this Mac did not know would end each connection before a new request got through. Its
/// answer is acked and dropped, files and all, and then the entry goes.
public struct ForgottenSession: Codable, Equatable, Sendable {
    /// The other Mac's device id.
    let peerID: String
    /// The session's id.
    let id: UUID
}
