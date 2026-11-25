import Foundation
import Network
import Testing

@testable import PeerLink

/// The real channel over loopback (127.0.0.1, no Bonjour): mutual TLS 1.3 with self-signed
/// certificates and pinned keys, judged on both ends.
struct NetworkPeerChannelTests {
    @Test func aPinnedMacGetsThroughAndOthersAreTurnedAway() async throws {
        let a = try TestMac("Mac A")
        let b = try TestMac("Mac B")
        let stranger = try TestMac("Stranger")
        let bOnA = b.asPeer
        try a.store.add(bOnA)
        try b.pair(with: a)
        // The stranger has B saved (as after B unpaired it), but B does not have the stranger.
        let bOnStranger = b.asPeer
        try stranger.store.add(bOnStranger)
        let listener = try PeerListener(identity: b.identity, store: b.store, window: PairingWindow(), place: .loopback)
        defer { listener.stop() }
        let address = NWEndpoint.hostPort(host: "127.0.0.1", port: try await listener.start())

        try await withDeadline(20) {
            // A paired Mac's session gets through, and frames go both ways.
            let fromA = try await NetworkPeerChannel.connect(to: address, for: .session(bOnA), as: a.identity, store: a.store)
            var incoming = listener.incoming.makeAsyncIterator()
            guard case .session(let onB, let peer) = await incoming.next() else {
                Issue.record("B should have accepted A's session")
                return
            }
            #expect(peer.deviceID == a.identity.deviceID && fromA.remoteKey == b.key)
            try await fromA.send(Data("こんにちは".utf8))
            #expect(try await onB.receive() == Data("こんにちは".utf8))
            try await onB.send(Data("どうも".utf8))
            #expect(try await fromA.receive() == Data("どうも".utf8))

            // B turns away a key it has not pinned (TLS 1.3 lets the dialer finish first, so the
            // stranger hears it at its first receive at the latest).
            await #expect(throws: PeerLinkError.refusedByPeer) {
                let fromStranger = try await NetworkPeerChannel.connect(
                    to: address, for: .session(bOnStranger), as: stranger.identity, store: stranger.store)
                _ = try await fromStranger.receive()
            }

            // The dialer pins too: an address that answers with another Mac's key is refused.
            await #expect(throws: PeerLinkError.unexpectedPeer) {
                try await NetworkPeerChannel.connect(to: address, for: .session(stranger.asPeer), as: a.identity, store: a.store)
            }
        }
    }
}
