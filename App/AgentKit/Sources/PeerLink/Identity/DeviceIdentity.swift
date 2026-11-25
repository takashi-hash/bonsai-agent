import CryptoKit
import Foundation
import Network
import Security

/// This Mac as other Macs know it: a random device id and a long-term P-256 key, made on first use
/// and kept in the key store. The id stays when nothing else does, so a Mac that comes back with a
/// new key (the app reinstalled, the keychain reset) is recognized and its new key is warned about.
public struct DeviceIdentity: Sendable {
    public let deviceID: String
    let privateKey: P256.Signing.PrivateKey

    public var key: PeerKey { PeerKey(privateKey.publicKey) }

    /// The identity saved in `store`, or a new one saved there.
    public static func loadOrCreate(in store: any KeyStore) throws -> DeviceIdentity {
        if let saved = try store.data(for: storeName) {
            let stored = try JSONDecoder().decode(Stored.self, from: saved)
            return DeviceIdentity(deviceID: stored.deviceID, privateKey: try P256.Signing.PrivateKey(rawRepresentation: stored.key))
        }
        let identity = DeviceIdentity(deviceID: UUID().uuidString, privateKey: P256.Signing.PrivateKey())
        try store.save(JSONEncoder().encode(Stored(deviceID: identity.deviceID, key: identity.privateKey.rawRepresentation)), for: storeName)
        return identity
    }

    /// Whether a device id or key the other side presented is this Mac's own (a copy of this Mac's
    /// identity, or a connection to itself).
    func isSelf(deviceID: String, key: PeerKey) -> Bool {
        deviceID == self.deviceID || key == self.key
    }

    /// What TLS shows the other Mac: a fresh self-signed certificate over the long-term key.
    func tlsIdentity() throws -> sec_identity_t {
        let certificate = try SelfSignedCertificate.der(for: privateKey, deviceID: deviceID)
        guard let identity = sec_identity_create(try TLSIdentity.make(key: privateKey, certificate: certificate)) else {
            throw PeerLinkError.identityUnavailable("TLS の身元を作れません")
        }
        return identity
    }

    static let storeName = "identity"

    private struct Stored: Codable {
        let deviceID: String
        let key: Data
    }
}
