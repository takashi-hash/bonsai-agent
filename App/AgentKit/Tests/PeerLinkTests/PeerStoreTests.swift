import Foundation
import Testing

@testable import PeerLink

/// The list of paired Macs in the key store: it survives a restart, pairing the same device again
/// replaces its entry, and unpairing forgets only that Mac, on this side only.
struct PeerStoreTests {
    @Test func pairingsSurviveARestartAndUnpairingForgetsOnlyThatMac() throws {
        let keys = InMemoryKeyStore()
        let first = try TestMac("first").asPeer
        let second = try TestMac("second").asPeer
        let firstAgain = PairedPeer(deviceID: first.deviceID, name: "first", key: try TestMac("new key").key, pairedAt: .now)

        let store = try PeerStore(store: keys)
        try store.add(first)
        try store.add(second)
        try store.add(firstAgain)
        #expect(try PeerStore(store: keys).all == [second, firstAgain])

        try PeerStore(store: keys).unpair(second.deviceID)
        #expect(try PeerStore(store: keys).all == [firstAgain])
    }
}
