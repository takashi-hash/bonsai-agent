import CryptoKit
import Foundation
import Security

/// The X.509 v3 certificate a Mac shows in the TLS handshake: self-signed with its long-term
/// P-256 key, with the device id as the common name. Nobody trusts it for its signature; the other
/// Mac accepts it only when its key is the one pinned at pairing. The device id is there so that a
/// known device showing a different key can be named in the warning (TLS 1.3 sends certificates
/// encrypted, so it is not visible on the network).
enum SelfSignedCertificate {
    static func der(for key: P256.Signing.PrivateKey, deviceID: String) throws -> Data {
        let ecdsaWithSHA256 = DER.sequence(DER.objectIdentifier("1.2.840.10045.4.3.2"))
        let name = DER.sequence(DER.set(DER.sequence(DER.objectIdentifier("2.5.4.3"), DER.utf8String(deviceID))))
        let serial = SecureRandom.bytes(16)
        let extensions = DER.explicit(
            3,
            DER.sequence(
                // Basic constraints, critical: not a certificate authority.
                DER.sequence(DER.objectIdentifier("2.5.29.19"), DER.true, DER.octetString(DER.sequence())),
                // Key usage, critical: digital signature only.
                DER.sequence(DER.objectIdentifier("2.5.29.15"), DER.true, DER.octetString([0x03, 0x02, 0x07, 0x80]))))
        let toBeSigned = DER.sequence(
            DER.explicit(0, DER.integer(2)),
            DER.integer(unsigned: serial),
            ecdsaWithSHA256,
            name,
            DER.sequence(DER.utcTime(.now.addingTimeInterval(-86_400)), DER.generalizedTime("99991231235959Z")),
            name,
            Array(key.publicKey.derRepresentation),
            extensions)
        let signature = try key.signature(for: Data(toBeSigned)).derRepresentation
        return Data(DER.sequence(toBeSigned, ecdsaWithSHA256, DER.bitString(Array(signature))))
    }
}
