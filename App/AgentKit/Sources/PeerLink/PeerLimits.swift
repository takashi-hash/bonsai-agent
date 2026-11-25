import Foundation

/// The limits that keep another Mac from tying this one up: sizes, counts and times, in one place
/// with their reasons.
public enum PeerLimits {
    /// The largest frame, which is one message on the wire. A file chunk (base64, a third larger)
    /// with its envelope fits with room; anything larger is refused before it is read.
    static let frameBytes = 512 * 1024

    /// Raw bytes per file chunk.
    static let chunkBytes = 64 * 1024

    /// Files one request or result may carry.
    public static let filesPerMessage = 32

    /// Connections the listener keeps at once, handshakes included. More are dropped at once.
    static let connections = 8

    /// How long a connection may take to finish its TLS handshake (seconds).
    static let handshake: TimeInterval = 10

    /// Bytes one session may receive.
    static let sessionQuota: Int64 = 2 * 1024 * 1024 * 1024

    /// Free disk space that must remain after received files.
    static let freeSpaceReserve: Int64 = 1024 * 1024 * 1024

    /// Message ids remembered per session for dropping duplicates (a session has a handful of
    /// messages; the cap stops a peer from filling memory with fresh ids).
    static let rememberedMessages = 1_024

    /// How long a pairing window stays open (seconds), and how many pairings may start in it.
    public static let pairingWindow: TimeInterval = 180
    public static let pairingAttempts = 3
}
