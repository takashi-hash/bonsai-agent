import Foundation

@testable import AgentUI
@testable import PeerLink

/// One Mac for the pairing tests: its identity and paired Macs in memory.
struct TestMac {
    let me: ThisMac

    init(_ name: String) throws {
        let keys = InMemoryKeyStore()
        me = ThisMac(identity: try DeviceIdentity.loadOrCreate(in: keys), store: try PeerStore(store: keys), name: name)
    }

    var key: PeerKey { me.identity.key }

    /// This Mac as another Mac saves it after pairing.
    var asPeer: PairedPeer {
        PairedPeer(deviceID: me.identity.deviceID, name: me.name, key: key, pairedAt: .now)
    }
}
