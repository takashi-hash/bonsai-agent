import Foundation

/// The pairing's messages, one JSON frame each, in the order of Bluetooth LE Secure Connections
/// numeric comparison: commit, then reveal. Their version is the TLS application protocol
/// ("bonsai-pair/1"), so a Mac with another version is refused in the handshake.
enum PairingMessage: Codable {
    /// 1, initiator → responder: who it is, and only a hash of what it will reveal.
    case commit(deviceID: String, name: String, commitment: Data)
    /// 2, responder → initiator: who it is, and its values in the open.
    case offer(deviceID: String, name: String, reveal: PairingReveal)
    /// 3, initiator → responder: the values it committed to.
    case reveal(PairingReveal)
    /// 4, both, once their person said the codes match.
    case confirm(Data)
    /// Either side, in place of anything else: the codes differ, or it gave up.
    case abort
}
