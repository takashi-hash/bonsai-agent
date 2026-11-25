import Foundation
import Synchronization

/// The messages of one channel with a paired Mac. It numbers the frames it sends (from 1, in each
/// direction) and holds the other side to the next number, so a repeated or old frame ends the
/// connection; it holds the other side to the sessions this Mac shares with it (SessionBook) and
/// marks a message already kept as a copy; and it carries a message's files as chunks right after it.
public final class PeerConnection: Sendable {
    /// A message from the other side, with where its files were saved. A copy of one kept before
    /// (`isCopy`: sent again because its ack was lost, or after a restart) comes without its files,
    /// so the caller can ack it again; nothing else should be done with it.
    public struct Received: Sendable {
        public let session: UUID
        public let message: PeerMessage
        public let files: [URL]
        public let isCopy: Bool
    }

    public let peer: PairedPeer
    private let channel: any PeerChannel
    private let sessions: SessionBook
    private let lastSent = Mutex<UInt64>(0)
    private let lastReceived = Mutex<UInt64>(0)
    private let sends = SendQueue()

    /// Throws `unexpectedPeer` when the channel's other end is not `peer`.
    public init(channel: any PeerChannel, peer: PairedPeer, sessions: SessionBook) throws {
        guard channel.remoteKey == peer.key else { throw PeerLinkError.unexpectedPeer }
        self.channel = channel
        self.peer = peer
        self.sessions = sessions
    }

    /// Sends `message` in `session`, then the files: their names, sizes and SHA-256 go with the
    /// message, their bytes follow in chunks. Only a request or a result carries files. A request
    /// opens the session. Sends run one at a time, so another message never splits a file.
    ///
    /// Any failure in a send (a file that cannot be read or changed size, a channel error) closes the
    /// channel: the other side would otherwise wait for chunks that never come, and the next frame
    /// would break the stream. The message is sent again, whole, on a new connection.
    public func send(_ message: PeerMessage, in session: UUID, files: [URL] = []) async throws {
        switch message.body {
        case .request, .result: break
        default: guard files.isEmpty else { throw PeerLinkError.malformedMessage("ファイルを付けられるのは依頼と結果だけです") }
        }
        try await sends.run { [self] in
            do {
                let outgoing = try files.map(OutgoingFile.init)
                guard outgoing.count <= PeerLimits.filesPerMessage else { throw PeerLinkError.tooManyFiles(outgoing.count) }
                if case .request = message.body { sessions.open(session, with: peer) }
                try await send(.message(message, files: outgoing.map(\.info)), in: session)
                for (index, file) in outgoing.enumerated() {
                    try await file.chunks { offset, bytes in
                        try await send(.chunk(.init(file: index, offset: offset, bytes: bytes)), in: session)
                    }
                }
            } catch {
                channel.close()
                throw error
            }
        }
    }

    /// The next message from the other side, with its files saved in their session's folder in
    /// `received`; nil once the channel closed. A copy of a message already kept comes as one
    /// (`isCopy`), its files skipped.
    public func receive(savingFilesIn received: ReceivedFolder) async throws -> Received? {
        try await receive(savingFilesWith: ReceivedFileWriter(received))
    }

    /// `receive(savingFilesIn:)` with the writer's limits chosen (tests).
    func receive(savingFilesWith writer: ReceivedFileWriter) async throws -> Received? {
        guard let envelope = try await next() else { return nil }
        guard case .message(let message, let files) = envelope.content else {
            throw PeerLinkError.malformedMessage("ファイルの断片が、そのメッセージより先に来ました")
        }
        let session = envelope.session
        switch try sessions.admit(message, in: session, from: peer) {
        case .duplicate:
            for (index, file) in files.enumerated() {
                try await file.readChunks(from: { try await chunk(of: index, at: $0, in: session) }, into: { _ in })
            }
            return Received(session: session, message: message, files: [], isCopy: true)
        case .new:
            let saved = try await writer.receive(files, session: session) { try await chunk(of: $0, at: $1, in: session) }
            sessions.keep(message.id, in: session, from: peer)
            return Received(session: session, message: message, files: saved, isCopy: false)
        }
    }

    public func close() {
        channel.close()
    }

    private func send(_ content: Envelope.Content, in session: UUID) async throws {
        let sequence = lastSent.withLock {
            $0 += 1
            return $0
        }
        try await channel.send(WireFormat.encode(Envelope(session: session, sequence: sequence, content: content)))
    }

    /// The next frame, which must carry the next sequence number.
    private func next() async throws -> Envelope? {
        guard let frame = try await channel.receive() else { return nil }
        let envelope = try WireFormat.decode(frame)
        try lastReceived.withLock { last in
            guard envelope.sequence == last + 1 else {
                throw PeerLinkError.unexpectedSequence(expected: last + 1, received: envelope.sequence)
            }
            last = envelope.sequence
        }
        return envelope
    }

    /// The bytes of the next chunk, which must be of file `index` at `offset`, in the session of the
    /// message it follows.
    private func chunk(of index: Int, at offset: Int64, in session: UUID) async throws -> Data {
        guard let envelope = try await next() else { throw PeerLinkError.closed }
        guard case .chunk(let chunk) = envelope.content, chunk.file == index, chunk.offset == offset else {
            throw PeerLinkError.malformedMessage("ファイルの断片が順番どおりに来ません")
        }
        guard envelope.session == session else { throw PeerLinkError.malformedMessage("ファイルの断片が別の依頼のものです") }
        return chunk.bytes
    }

    /// Runs operations one after another, in the order they were asked for.
    private actor SendQueue {
        private var last: Task<Void, Never>?

        func run(_ operation: @escaping @Sendable () async throws -> Void) async throws {
            let previous = last
            let task = Task {
                await previous?.value
                try await operation()
            }
            last = Task { _ = await task.result }
            try await task.value
        }
    }
}
