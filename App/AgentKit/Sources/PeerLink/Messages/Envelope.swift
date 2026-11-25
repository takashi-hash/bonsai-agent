import Foundation

/// One frame of a session as PeerConnection sees it: which session, its number in this direction on
/// this channel, and either a message (with the files that will follow it) or a chunk of one of
/// those files.
struct Envelope: Equatable, Sendable {
    enum Content: Equatable, Sendable {
        case message(PeerMessage, files: [FileInfo])
        case chunk(Chunk)
    }

    /// Bytes of the message's `file`-th file (from 0), starting at `offset`.
    struct Chunk: Equatable, Sendable {
        let file: Int
        let offset: Int64
        let bytes: Data
    }

    let session: UUID
    let sequence: UInt64
    let content: Content
}
