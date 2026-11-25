import Foundation

/// Who may finish a TLS handshake with this Mac. Decided in the handshake, from the key and device
/// id in the other side's certificate and what the connection is for; the key decides, the device
/// id only names a known Mac whose key changed.
struct PeerAdmission: Sendable {
    /// What a connection is for.
    enum Purpose: Sendable {
        /// Accepting a session (TLS application protocol "bonsai-session/1") from any paired Mac.
        case acceptingSession
        /// Accepting a pairing ("bonsai-pair/1") from any Mac while the window is open.
        case acceptingPairing(PairingWindow)
        /// Dialing a paired Mac for a session: only its pinned key will do.
        case dialingSession(PairedPeer)
        /// Dialing to pair: any key (the pairing compares it on both screens).
        case dialingPairing
    }

    let identity: DeviceIdentity
    let store: PeerStore

    /// Why the other side is turned away, or nil when it is let in.
    func refusal(for purpose: Purpose, deviceID: String, key: PeerKey) -> PeerLinkError? {
        if identity.isSelf(deviceID: deviceID, key: key) { return .ownDevice }
        switch purpose {
        case .acceptingSession:
            switch store.recognize(deviceID: deviceID, key: key) {
            case .paired: return nil
            case .keyChanged(let peer): return .keyChanged(peer)
            case .unknown: return .notPaired
            }
        case .acceptingPairing(let window):
            return window.isOpen ? nil : .pairingClosed
        case .dialingSession(let peer):
            if key == peer.key { return nil }
            return deviceID == peer.deviceID ? .keyChanged(peer) : .unexpectedPeer
        case .dialingPairing:
            return nil
        }
    }
}
