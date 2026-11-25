import Foundation
import Synchronization

/// A key store in memory: for the tests of PeerLink and of the code built on it, which must never
/// touch the login keychain.
public final class InMemoryKeyStore: KeyStore {
    private let items = Mutex<[String: Data]>([:])

    public init() {}

    public func data(for name: String) throws -> Data? {
        items.withLock { $0[name] }
    }

    public func contains(_ name: String) throws -> Bool {
        items.withLock { $0[name] != nil }
    }

    public func save(_ data: Data, for name: String) throws {
        items.withLock { $0[name] = data }
    }

    public func remove(_ name: String) throws {
        _ = items.withLock { $0.removeValue(forKey: name) }
    }
}
