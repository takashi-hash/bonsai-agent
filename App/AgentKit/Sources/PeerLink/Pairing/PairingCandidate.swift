import CryptoKit
import Foundation

/// A pairing whose codes are ready to compare. Nothing is saved until both people said the codes
/// match: `confirm` sends this side's confirmation, waits for the other side's, checks it, and only
/// then saves the peer. `reject` tells the other side the codes differ. Either way the pairing
/// connection closes. If one side saves and the other runs out of time before the confirmation
/// reaches it, only the first keeps the pairing; that entry is harmless, because the other Mac turns
/// its connections away (`notPaired`, seen as `refusedByPeer`) and has no entry to dial it with, so
/// pairing again (or unpairing) is all it takes.
public final class PairingCandidate: Sendable {
    /// The six digits to compare with the other Mac's screen.
    public let code: String
    /// The other Mac as it will be saved (its name made safe to show).
    public let peer: PairedPeer
    /// An earlier pairing with the same device under another key: the person should hear that its
    /// key changed before confirming.
    public let replaces: PairedPeer?

    private let role: PairingTranscript.Role
    private let transcript: PairingTranscript
    private let secret: SharedSecret
    private let exchange: PairingExchange
    private let store: PeerStore
    private let window: PairingWindow

    init(
        role: PairingTranscript.Role, mine: PairingTranscript.Side, theirs: PairingTranscript.Side,
        agreement: Curve25519.KeyAgreement.PrivateKey, exchange: PairingExchange, store: PeerStore, window: PairingWindow
    ) throws {
        transcript =
            role == .initiator
            ? PairingTranscript(initiator: mine, responder: theirs) : PairingTranscript(initiator: theirs, responder: mine)
        secret = try PairingReveal.secret(agreement, with: theirs.reveal)
        code = transcript.code
        peer = PairedPeer(
            deviceID: theirs.deviceID, name: NameCleaner.peerName(theirs.name), key: theirs.reveal.identityKey, pairedAt: .now)
        if case .keyChanged(let previous) = store.recognize(deviceID: peer.deviceID, key: peer.key) {
            replaces = previous
        } else {
            replaces = nil
        }
        self.role = role
        self.exchange = exchange
        self.store = store
        self.window = window
    }

    /// The person said the codes match. Returns the saved peer once the other side said so too.
    /// After the window's time is up nothing is sent or saved, so neither side keeps the other.
    public func confirm() async throws -> PairedPeer {
        do {
            guard window.isOpen else { throw PeerLinkError.pairingClosed }
            try await exchange.send(.confirm(transcript.confirmation(by: role, secret: secret)))
            guard case .confirm(let theirs) = try await exchange.receive() else {
                throw PeerLinkError.malformedMessage("相手の確認が来るはずでした")
            }
            guard transcript.isValid(theirs, by: role == .initiator ? .responder : .initiator, secret: secret) else {
                throw PeerLinkError.confirmationFailed
            }
            guard window.isOpen else { throw PeerLinkError.pairingClosed }
            try store.add(peer)
            window.close()
            exchange.finish()
            return peer
        } catch {
            await exchange.abort()
            throw error
        }
    }

    /// The person said the codes differ (or left): the other side is told, nothing is saved.
    public func reject() async {
        await exchange.abort()
    }
}
