import CryptoKit
import Foundation

/// What one side of a pairing reveals: its long-term key, a fresh X25519 key for this pairing and a
/// fresh nonce. The initiator first sends only `commitment`, a hash of all three, and reveals them
/// after it has seen the responder's, so neither side can pick its values to steer the code.
struct PairingReveal: Codable, Equatable {
    let identityKey: PeerKey
    let agreementKey: Data
    let nonce: Data

    /// A fresh reveal for `identity`, with the private half of its X25519 key.
    static func make(for identity: DeviceIdentity) -> (PairingReveal, Curve25519.KeyAgreement.PrivateKey) {
        let agreement = Curve25519.KeyAgreement.PrivateKey()
        let reveal = PairingReveal(
            identityKey: identity.key, agreementKey: agreement.publicKey.rawRepresentation, nonce: Data(SecureRandom.bytes(32)))
        return (reveal, agreement)
    }

    init(identityKey: PeerKey, agreementKey: Data, nonce: Data) {
        self.identityKey = identityKey
        self.agreementKey = agreementKey
        self.nonce = nonce
    }

    /// Refuses anything but 32-byte X25519 keys and nonces (the commitment relies on fixed lengths).
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        identityKey = try container.decode(PeerKey.self, forKey: .identityKey)
        agreementKey = try container.decode(Data.self, forKey: .agreementKey)
        nonce = try container.decode(Data.self, forKey: .nonce)
        guard agreementKey.count == 32, nonce.count == 32 else {
            throw PeerLinkError.malformedMessage("鍵か乱数の長さが違います")
        }
    }

    /// SHA-256 over the three values (fixed lengths, so plain concatenation is unambiguous).
    var commitment: Data {
        Data(SHA256.hash(data: identityKey.x963 + agreementKey + nonce))
    }

    /// The secret this side shares with the side that revealed `other`.
    static func secret(_ agreement: Curve25519.KeyAgreement.PrivateKey, with other: PairingReveal) throws -> SharedSecret {
        try agreement.sharedSecretFromKeyAgreement(with: Curve25519.KeyAgreement.PublicKey(rawRepresentation: other.agreementKey))
    }
}
