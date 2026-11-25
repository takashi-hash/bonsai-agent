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
            return Self.refusal(store.recognize(deviceID: deviceID, key: key), unknown: .notPaired)
        case .acceptingPairing(let window):
            return window.isOpen ? nil : .pairingClosed
        case .dialingSession(let peer):
            return Self.refusal(PeerStore.Recognition(deviceID: deviceID, key: key, among: [peer]), unknown: .unexpectedPeer)
        case .dialingPairing:
            return nil
        }
    }

    /// A session's refusal by what this Mac knows of the other side: `unknown` when it knows
    /// neither its key nor its device id.
    private static func refusal(_ recognition: PeerStore.Recognition, unknown: PeerLinkError) -> PeerLinkError? {
        switch recognition {
        case .paired: nil
        case .keyChanged(let peer): .keyChanged(peer)
        case .unknown: unknown
        }
    }
}
