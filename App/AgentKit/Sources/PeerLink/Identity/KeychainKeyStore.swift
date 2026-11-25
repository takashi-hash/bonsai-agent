import Foundation
import Security

/// KeyStore in the login keychain: one generic password per name, under `service`.
///
/// The data protection keychain would be the first choice, but it needs a keychain-access-groups
/// (or application-identifier) entitlement backed by a provisioning profile, which the ad hoc–signed
/// app does not have: SecItemAdd answers errSecMissingEntitlement (-34018). The file-based login
/// keychain gives the same protection as "when unlocked, this device only": its items are never
/// synced (only data protection items go to iCloud Keychain), they are locked with the login
/// keychain, and their access list trusts only the app that made them. It ignores
/// kSecAttrAccessible, so that is not passed. With ad hoc signing every build is a different app to
/// that list, so after a rebuild macOS asks once whether the app may use its own items.
public struct KeychainKeyStore: KeyStore {
    /// Tells this copy's items apart: two copies with different library folders (BONSAI_LIBRARY)
    /// must not share one identity, or each would take the other for itself.
    let service: String

    public init(service: String) {
        self.service = service
    }

    public func data(for name: String) throws -> Data? {
        var query = item(name)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        try check(status)
        return result as? Data
    }

    public func contains(_ name: String) throws -> Bool {
        let status = SecItemCopyMatching(item(name) as CFDictionary, nil)
        if status == errSecItemNotFound { return false }
        try check(status)
        return true
    }

    public func save(_ data: Data, for name: String) throws {
        let status = SecItemUpdate(item(name) as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        guard status == errSecItemNotFound else { return try check(status) }
        try check(SecItemAdd(item(name).merging([kSecValueData as String: data]) { $1 } as CFDictionary, nil))
    }

    public func remove(_ name: String) throws {
        let status = SecItemDelete(item(name) as CFDictionary)
        if status != errSecItemNotFound { try check(status) }
    }

    private func item(_ name: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
            kSecAttrAccount as String: name, kSecAttrSynchronizable as String: false,
        ]
    }

    private func check(_ status: OSStatus) throws {
        guard status == errSecSuccess else {
            throw PeerLinkError.identityUnavailable(
                "キーチェーンを使えません: \(SecCopyErrorMessageString(status, nil) as String? ?? "\(status)")")
        }
    }
}
