/// Why pairing, a connection, a message or a received file failed. Its description is short and
/// technical (logs, test failures); the person reads PeerProblem's words (AgentUI), and none of it
/// goes to the model.
public enum PeerLinkError: Error, Equatable, Sendable, CustomStringConvertible {
    /// The keychain, the certificate or the TLS identity could not be made or read.
    case identityUnavailable(String)

    // Who is on the other side
    /// The other side's key is not one this Mac paired with.
    case notPaired
    /// A device this Mac paired with came back with a different key (reinstalled, or someone
    /// pretending to be it). It must be paired again.
    case keyChanged(PairedPeer)
    /// The other side is this Mac itself (or a copy of its identity).
    case ownDevice
    /// The address answered with a different Mac from the one asked for.
    case unexpectedPeer
    /// The other Mac turned this one away in the handshake: it does not have this Mac paired (any
    /// more), or its pairing window is closed.
    case refusedByPeer

    // Pairing
    /// Pairing is not accepted now: the window is closed, its time is up or its attempts are used.
    case pairingClosed
    /// What the other Mac revealed is not what it committed to first.
    case commitmentMismatch
    /// The other Mac's confirmation does not match this side's transcript.
    case confirmationFailed
    /// The other side ended the pairing (its person saw a different code, or gave up).
    case pairingAborted

    // The connection and its messages
    /// macOS does not let the app use the local network (System Settings > Privacy & Security >
    /// Local Network).
    case localNetworkDenied
    case handshakeTimedOut
    case connectionFailed(String)
    /// The other side closed the connection in the middle of an exchange.
    case closed
    case unsupportedVersion(Int)
    case messageTooLarge(Int)
    case malformedMessage(String)
    /// A message's sequence number is not the next one (repeated or old).
    case unexpectedSequence(expected: UInt64, received: UInt64)
    /// A message names a session this Mac has not opened with that Mac.
    case unknownSession
    /// A second request in a session that already has one.
    case sessionInUse

    // Received files
    case tooManyFiles(Int)
    /// The files would take the session past its quota.
    case quotaExceeded
    /// The disk would have too little space left after the files.
    case notEnoughSpace
    /// A file came with a different size from the one declared.
    case sizeMismatch(String)
    /// A file's content does not match its declared SHA-256.
    case hashMismatch(String)
    /// The folder for received files is a symbolic link or not a folder.
    case unsafeFolder(String)
    case cannotWrite(String)

    public var description: String {
        switch self {
        case .identityUnavailable(let reason): "identity unavailable: \(reason)"
        case .notPaired: "not paired"
        case .keyChanged(let peer): "key changed: \(peer.deviceID)"
        case .ownDevice: "own device"
        case .unexpectedPeer: "unexpected peer"
        case .refusedByPeer: "refused by peer"
        case .pairingClosed: "pairing closed"
        case .commitmentMismatch: "commitment mismatch"
        case .confirmationFailed: "confirmation failed"
        case .pairingAborted: "pairing aborted"
        case .localNetworkDenied: "local network denied"
        case .handshakeTimedOut: "handshake timed out"
        case .connectionFailed(let reason): "connection failed: \(reason)"
        case .closed: "closed"
        case .unsupportedVersion(let version): "unsupported version \(version)"
        case .messageTooLarge(let bytes): "message too large: \(bytes) bytes"
        case .malformedMessage(let reason): "malformed message: \(reason)"
        case .unexpectedSequence(let expected, let received): "unexpected sequence: \(received), expected \(expected)"
        case .unknownSession: "unknown session"
        case .sessionInUse: "session in use"
        case .tooManyFiles(let count): "too many files: \(count)"
        case .quotaExceeded: "quota exceeded"
        case .notEnoughSpace: "not enough space"
        case .sizeMismatch(let name): "size mismatch: \(name)"
        case .hashMismatch(let name): "hash mismatch: \(name)"
        case .unsafeFolder(let path): "unsafe folder: \(path)"
        case .cannotWrite(let reason): "cannot write: \(reason)"
        }
    }
}
