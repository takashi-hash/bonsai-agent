import Foundation

/// Everything PeerLink keeps in a key store, as one thing: this Mac's identity (DeviceIdentity) and
/// the Macs it paired with (PeerStore). For erasing the app's data, which removes them with the rest.
public enum PeerLinkItems {
    /// Whether any of them is there (looking, not reading: the keychain does not ask for that).
    public static func exist(in store: any KeyStore) throws -> Bool {
        try names.contains { try store.contains($0) }
    }

    /// Removes them all; the next time this Mac connects it makes a new identity, and every Mac must
    /// be paired again.
    public static func remove(from store: any KeyStore) throws {
        for name in names { try store.remove(name) }
    }

    private static let names = [DeviceIdentity.storeName, PeerStore.storeName]
}
