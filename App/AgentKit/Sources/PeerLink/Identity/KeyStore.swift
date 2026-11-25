import Foundation

/// Where PeerLink keeps what must stay on this Mac: its own identity (device id and private key) and
/// the Macs it paired with. KeychainKeyStore in the app; InMemoryKeyStore in the tests.
public protocol KeyStore: Sendable {
    /// The data saved under `name`, or nil when there is none.
    func data(for name: String) throws -> Data?

    /// Whether something is saved under `name`, without reading it (the keychain asks the person
    /// before an app reads an item, not before it looks whether there is one).
    func contains(_ name: String) throws -> Bool

    /// Saves `data` under `name`, replacing what was there.
    func save(_ data: Data, for name: String) throws

    /// Removes what is saved under `name` (nothing happens when there is none).
    func remove(_ name: String) throws
}
