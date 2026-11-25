import Foundation

/// Pairs this Mac with another over a channel opened for pairing, so that each learns the other's
/// long-term key and both people confirm it by comparing a six-digit code.
///
/// The order is commit, then reveal: the initiator sends a hash of its values, the responder sends
/// its own in the open, the initiator reveals, and the responder checks the hash. The key each side
/// pairs with must be the one it showed in the TLS handshake. Each pairing takes one attempt from a
/// window (PairingWindow), and must end before the window's time is up.
public enum Pairing {
    /// The side whose person picked the other Mac: commits first, reveals last. Its window is its
    /// own, opened for this one attempt (the other Mac's window is the one its person opened).
    public static func initiate(
        over channel: any PeerChannel, as identity: DeviceIdentity, named name: String, store: PeerStore
    ) async throws -> PairingCandidate {
        let window = PairingWindow()
        window.open(attempts: 1)
        let exchange = try PairingExchange(channel: channel, window: window)
        return try await abortingOnError(exchange) {
            let (mine, agreement) = PairingReveal.make(for: identity)
            try await exchange.send(.commit(deviceID: identity.deviceID, name: name, commitment: mine.commitment))
            guard case .offer(let deviceID, let theirName, let theirs) = try await exchange.receive() else {
                throw PeerLinkError.malformedMessage("相手の鍵が来るはずでした")
            }
            try check(theirs, deviceID: deviceID, in: exchange, against: identity)
            try await exchange.send(.reveal(mine))
            return try PairingCandidate(
                role: .initiator, mine: .init(deviceID: identity.deviceID, name: name, reveal: mine),
                theirs: .init(deviceID: deviceID, name: theirName, reveal: theirs), agreement: agreement,
                exchange: exchange, store: store, window: window)
        }
    }

    /// The side that accepted the connection while its window was open: takes an attempt from it.
    public static func respond(
        over channel: any PeerChannel, as identity: DeviceIdentity, named name: String, store: PeerStore,
        window: PairingWindow
    ) async throws -> PairingCandidate {
        let exchange = try PairingExchange(channel: channel, window: window)
        return try await abortingOnError(exchange) {
            guard case .commit(let deviceID, let theirName, let commitment) = try await exchange.receive() else {
                throw PeerLinkError.malformedMessage("相手の約束が来るはずでした")
            }
            let (mine, agreement) = PairingReveal.make(for: identity)
            try await exchange.send(.offer(deviceID: identity.deviceID, name: name, reveal: mine))
            guard case .reveal(let theirs) = try await exchange.receive() else {
                throw PeerLinkError.malformedMessage("相手の鍵が来るはずでした")
            }
            guard theirs.commitment == commitment else { throw PeerLinkError.commitmentMismatch }
            try check(theirs, deviceID: deviceID, in: exchange, against: identity)
            return try PairingCandidate(
                role: .responder, mine: .init(deviceID: identity.deviceID, name: name, reveal: mine),
                theirs: .init(deviceID: deviceID, name: theirName, reveal: theirs), agreement: agreement,
                exchange: exchange, store: store, window: window)
        }
    }

    /// Runs one side's steps; when one fails, the other side is told and the channel closes.
    private static func abortingOnError(
        _ exchange: PairingExchange, _ steps: () async throws -> PairingCandidate
    ) async throws -> PairingCandidate {
        do {
            return try await steps()
        } catch {
            await exchange.abort()
            throw error
        }
    }

    private static func check(
        _ theirs: PairingReveal, deviceID: String, in exchange: PairingExchange, against identity: DeviceIdentity
    ) throws {
        guard !identity.isSelf(deviceID: deviceID, key: theirs.identityKey) else { throw PeerLinkError.ownDevice }
        guard theirs.identityKey == exchange.remoteKey else { throw PeerLinkError.unexpectedPeer }
    }
}
