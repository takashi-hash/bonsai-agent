import Foundation
import PeerLink
import Synchronization

/// The paired Macs whose requests' answers go back without this side's person confirming them
/// (「この Mac からの依頼は確認せずに返す」), by device id. It is the app's choice, not the link's, so
/// AgentUI keeps it in a key-store item of its own beside PeerLink's (the login keychain in the
/// app), not in the preferences: like the pairings, only the app can change it, which matters for a
/// choice that lets answers leave unseen; it is read with them, once the switch is first on; and
/// erasing the app's data removes it with them (PeerService.removeKeys). PeerService takes a Mac
/// out when it is unpaired or paired again, so a new pairing starts with it off.
final class ReturnsWithoutConfirmation: Sendable {
    static let storeName = "returns-without-confirmation"

    private let store: any KeyStore
    private let deviceIDs: Mutex<Set<String>>

    /// The Macs saved in `store` (none when nothing is saved).
    init(store: any KeyStore) throws {
        self.store = store
        let saved = try store.data(for: Self.storeName)
        deviceIDs = Mutex(try saved.map { try JSONDecoder().decode(Set<String>.self, from: $0) } ?? [])
    }

    var all: Set<String> {
        deviceIDs.withLock { $0 }
    }

    /// Puts the Mac `deviceID` in or takes it out, and saves when that changes anything; when saving
    /// fails, nothing changes.
    func set(_ on: Bool, for deviceID: String) throws {
        try deviceIDs.withLock { ids in
            var changed = ids
            if on { changed.insert(deviceID) } else { changed.remove(deviceID) }
            guard changed != ids else { return }
            try store.save(JSONEncoder().encode(changed), for: Self.storeName)
            ids = changed
        }
    }
}
