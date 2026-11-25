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

    /// A list saved before 「確認せずに返す」 existed reads with it off.
    @Test func aListSavedBeforeReturningWithoutConfirmationReadsWithItOff() throws {
        let keys = InMemoryKeyStore()
        let mac = try TestMac("Mac B")
        // A whole second, so the date reads back the same through JSONSerialization.
        let peer = PairedPeer(deviceID: mac.identity.deviceID, name: mac.name, key: mac.key, pairedAt: Date(timeIntervalSinceReferenceDate: 800_000_000))
        var saved = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode([peer])) as? [[String: Any]])
        saved[0]["returnsWithoutConfirmation"] = nil
        try keys.save(JSONSerialization.data(withJSONObject: saved), for: PeerStore.storeName)

        #expect(try PeerStore(store: keys).all == [peer])
    }
}
