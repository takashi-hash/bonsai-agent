import Foundation
import Network
import PeerLink
import Testing

@testable import AgentUI

/// One pairing as the settings follow it, between two Macs joined in memory: waiting, the code on
/// both screens, and what the two people said.
@MainActor
struct PairingFlowTests {
    /// B waits to be found; A tries the Macs nearby (one with its window closed, its own listener,
    /// then B). Both show one code and the other's name, then what each person said; A reports the
    /// pairing (PeerService's list follows it).
    @Test func bothScreensFollowOnePairingToTheEnd() async throws {
        let a = try TestMac("Mac A")
        let b = try TestMac("Mac B")
        let (fromA, intoB) = InMemoryPeerChannel.pair(a.key, b.key)
        let closed = NWEndpoint.hostPort(host: "192.0.2.1", port: 52341)
        let itself = NWEndpoint.hostPort(host: "192.0.2.2", port: 52341)
        let atB = NWEndpoint.hostPort(host: "192.0.2.3", port: 52341)
        let network = FakePeerNetwork()
        network.nearby = [closed, itself, atB]
        network.answers = [closed: .failure(.refusedByPeer), itself: .failure(.ownDevice), atB: .success(fromA)]
        let onA = PairingFlow(network: network.network)
        let onB = PairingFlow(network: FakePeerNetwork().network)
        var reportedOnA: [PairedPeer] = []
        onA.paired = { reportedOnA.append($0) }

        onB.beFound(port: FakePeerNetwork.port)
        guard case .waiting(.toBeFound(_, let addresses)) = onB.state else {
            Issue.record("B should wait to be found, not \(onB.state)")
            return
        }
        #expect(addresses == ["192.0.2.10:52341"] && onB.window.isOpen)
        onB.respond(over: intoB, as: b.me, named: b.name)
        onA.searchNearby(as: a.me, named: a.name)
        await waitUntil { onA.code != nil && onB.code != nil }
        #expect(onA.state == .codeShown(code: onB.code ?? "", peerName: "Mac B", replacing: nil))
        #expect(onB.state == .codeShown(code: onA.code ?? "", peerName: "Mac A", replacing: nil))

        let code = try #require(onA.code)
        onA.confirm()
        #expect(onA.state == .confirming(code: code, peerName: "Mac B"))
        onB.confirm()
        await waitUntil { onA.state == .confirmed(peerName: "Mac B") && onB.state == .confirmed(peerName: "Mac A") }
        #expect(onA.state == .confirmed(peerName: "Mac B") && onB.state == .confirmed(peerName: "Mac A"))
        #expect(reportedOnA.map(\.deviceID) == [b.asPeer.deviceID])
    }

    /// B's person says the codes differ: B shows that it did not pair, and A's confirmation fails
    /// with "the codes differed". A reached B at a typed address.
    @Test func aRejectedCodeShowsOnBothScreens() async throws {
        let a = try TestMac("Mac A")
        let b = try TestMac("Mac B")
        let (fromA, intoB) = InMemoryPeerChannel.pair(a.key, b.key)
        let network = FakePeerNetwork()
        network.answers = [.hostPort(host: "192.0.2.3", port: 52341): .success(fromA)]
        let onA = PairingFlow(network: network.network)
        let onB = PairingFlow(network: FakePeerNetwork().network)

        onB.beFound(port: FakePeerNetwork.port)
        onB.respond(over: intoB, as: b.me, named: b.name)
        onA.connect(to: " 192.0.2.3:52341 ", as: a.me, named: a.name)
        #expect(onA.state == .waiting(.connecting))
        await waitUntil { onA.code != nil && onB.code != nil }

        onB.reject()
        #expect(onB.state == .rejected)
        onA.confirm()
        await waitUntil { onA.state == .failed(.codesDiffered) }
        #expect(onA.state == .failed(.codesDiffered))
    }
}

extension PairingFlow {
    /// The code on screen, while there is one to compare.
    fileprivate var code: String? {
        guard case .codeShown(let code, _, _) = state else { return nil }
        return code
    }
}
