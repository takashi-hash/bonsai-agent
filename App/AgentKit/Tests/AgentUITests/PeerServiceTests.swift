import Foundation
import Testing

@testable import AgentUI
@testable import PeerLink

/// The other Macs for the app's life: the switch and the listener it runs, and where what the
/// listener lets in goes.
@MainActor
final class PeerServiceTests {
    /// Preferences of their own, removed after the test.
    private let suite = "peer-service-test-\(UUID().uuidString)"
    private lazy var defaults = UserDefaults(suiteName: suite)!

    deinit {
        UserDefaults.standard.removePersistentDomain(forName: suite)
    }

    private func service(_ network: FakePeerNetwork, keys: any KeyStore = InMemoryKeyStore()) -> PeerService {
        PeerService(keys: keys, defaultName: "テストの Mac", network: network.network, defaults: defaults)
    }

    /// On starts the listener and off stops it; the switch is kept, so the next launch listens again.
    @Test func theSwitchRunsTheListenerAndIsKeptForTheNextLaunch() async {
        let network = FakePeerNetwork()
        let peers = service(network)
        peers.turn(true)
        await waitUntil { peers.port != nil }
        #expect(network.listens == 1 && peers.port == FakePeerNetwork.port)

        let nextLaunch = FakePeerNetwork()
        let relaunched = service(nextLaunch)
        relaunched.start()
        await waitUntil { relaunched.port != nil }
        #expect(relaunched.isOn && nextLaunch.listens == 1)

        peers.beFound()
        peers.turn(false)
        #expect(network.stops == 1 && peers.port == nil && peers.pairing.state == .idle && !peers.pairing.window.isOpen)
        #expect(!defaults.bool(forKey: PeerService.onKey))
        relaunched.turn(false)
    }

    /// When macOS does not let the app use the local network, the switch goes back off and says why.
    @Test func aListenerThatCannotStartTurnsTheSwitchBackOff() async {
        let network = FakePeerNetwork()
        network.listenFailure = .localNetworkDenied
        let peers = service(network)
        peers.turn(true)
        await waitUntil { !peers.isOn }
        #expect(!peers.isOn && peers.problem == .localNetworkDenied && !defaults.bool(forKey: PeerService.onKey))
    }

    /// A paired Mac's session goes to `sessions`, a paired Mac with another key to the warnings
    /// (once), and a pairing nobody waits for is closed.
    @Test func whatTheListenerLetsInGoesWhereItBelongs() async throws {
        let network = FakePeerNetwork()
        let peers = service(network)
        peers.turn(true)
        await waitUntil { peers.port != nil }
        let other = try TestMac("Mac B")
        let peer = other.asPeer
        let (session, _) = InMemoryPeerChannel.pair(other.key, other.key)
        let (pairing, pairingFromB) = InMemoryPeerChannel.pair(other.key, other.key)

        network.letIn(.session(session, peer))
        var sessions = peers.sessions.makeAsyncIterator()
        #expect(await sessions.next()?.peer == peer)
        network.letIn(.keyChanged(peer))
        network.letIn(.keyChanged(peer))
        network.letIn(.pairing(pairing))
        #expect(try await pairingFromB.receive() == nil)
        #expect(peers.keyChanges == [peer])
    }

    /// 「この Mac からの依頼は確認せずに返す」 is kept with the keys, so the next launch has it;
    /// pairing that Mac again starts with it off, and unpairing takes it with the pairing.
    @Test func returningWithoutConfirmationIsKeptWithTheKeysAndGoesWithThePairing() async throws {
        let keys = InMemoryKeyStore()
        let other = try TestMac("Mac B").asPeer
        try PeerStore(store: keys).add(other)
        let peers = service(FakePeerNetwork(), keys: keys)
        peers.turn(true)
        await waitUntil { !peers.pairedPeers.isEmpty }
        #expect(peers.returnsWithoutConfirmation.isEmpty)

        peers.setReturnsWithoutConfirmation(true, for: other)
        #expect(peers.returnsWithoutConfirmation == [other.deviceID])
        #expect(try ReturnsWithoutConfirmation(store: keys).all == [other.deviceID])

        peers.pairing.paired(other)
        #expect(try peers.returnsWithoutConfirmation.isEmpty && ReturnsWithoutConfirmation(store: keys).all.isEmpty)

        peers.setReturnsWithoutConfirmation(true, for: other)
        peers.unpair(other)
        #expect(peers.pairedPeers.isEmpty && peers.returnsWithoutConfirmation.isEmpty)
        #expect(try PeerStore(store: keys).all.isEmpty && ReturnsWithoutConfirmation(store: keys).all.isEmpty)
        peers.turn(false)
    }
}
