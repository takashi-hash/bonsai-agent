import Foundation

@testable import PeerLink

/// One Mac for the tests: its identity, its paired peers and its pairing window, all in memory.
struct TestMac: Sendable {
    let name: String
    let identity: DeviceIdentity
    let store: PeerStore
    let window: PairingWindow

    init(_ name: String, window: PairingWindow = PairingWindow()) throws {
        let keys = InMemoryKeyStore()
        self.name = name
        identity = try DeviceIdentity.loadOrCreate(in: keys)
        store = try PeerStore(store: keys)
        self.window = window
        window.open()
    }

    var key: PeerKey { identity.key }

    /// This Mac as another Mac saves it after pairing.
    var asPeer: PairedPeer {
        PairedPeer(deviceID: identity.deviceID, name: name, key: key, pairedAt: .now)
    }

    /// Saves `other` as paired here, as a finished pairing would.
    func pair(with other: TestMac) throws {
        try store.add(other.asPeer)
    }

    /// A channel to `other`: this end and the other's.
    func channel(to other: TestMac) -> (InMemoryPeerChannel, InMemoryPeerChannel) {
        InMemoryPeerChannel.pair(key, other.key)
    }
}
