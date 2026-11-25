import Foundation
import Testing

@testable import PeerLink

/// Who gets through the TLS handshake, for each thing a connection can be for. The key decides; a
/// known device id with another key is named for the warning; this Mac's own id or key never gets in.
struct PeerAdmissionTests {
    @Test func whoGetsThroughForEachPurpose() throws {
        let me = try TestMac("me")
        let paired = try TestMac("paired")
        let stranger = try TestMac("stranger")
        let newKey = try TestMac("paired, reinstalled").key
        let pairedPeer = paired.asPeer
        try me.store.add(pairedPeer)
        let open = PairingWindow()
        open.open()
        let admission = PeerAdmission(identity: me.identity, store: me.store)

        typealias Shown = (deviceID: String, key: PeerKey)
        let mine: Shown = (me.identity.deviceID, me.key)
        let copyOfMine: Shown = (me.identity.deviceID, stranger.key)
        let pairedKey: Shown = (paired.identity.deviceID, paired.key)
        let changedKey: Shown = (paired.identity.deviceID, newKey)
        let unknown: Shown = (stranger.identity.deviceID, stranger.key)
        let rows: [(String, PeerAdmission.Purpose, Shown, PeerLinkError?)] = [
            ("session from a paired Mac", .acceptingSession, pairedKey, nil),
            ("session from a paired device with a new key", .acceptingSession, changedKey, .keyChanged(pairedPeer)),
            ("session from an unpaired Mac", .acceptingSession, unknown, .notPaired),
            ("session from this Mac", .acceptingSession, mine, .ownDevice),
            ("session from a copy of this Mac's id", .acceptingSession, copyOfMine, .ownDevice),
            ("pairing while the window is open", .acceptingPairing(open), unknown, nil),
            ("pairing while the window is closed", .acceptingPairing(PairingWindow()), unknown, .pairingClosed),
            ("pairing with this Mac", .acceptingPairing(open), mine, .ownDevice),
            ("dialing the paired Mac", .dialingSession(pairedPeer), pairedKey, nil),
            ("dialing the paired device, answered with a new key", .dialingSession(pairedPeer), changedKey, .keyChanged(pairedPeer)),
            ("dialing the paired Mac, answered by another", .dialingSession(pairedPeer), unknown, .unexpectedPeer),
            ("dialing to pair", .dialingPairing, unknown, nil),
            ("dialing to pair, answered by this Mac", .dialingPairing, mine, .ownDevice),
        ]
        for (name, purpose, shown, expected) in rows {
            #expect(admission.refusal(for: purpose, deviceID: shown.deviceID, key: shown.key) == expected, "\(name)")
        }
    }
}
