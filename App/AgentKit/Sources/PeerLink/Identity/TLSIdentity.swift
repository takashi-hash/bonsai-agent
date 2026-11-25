import CommonCrypto
import CryptoKit
import Foundation
import Security

/// Joins the long-term key and its certificate into the SecIdentity that TLS needs, without the
/// keychain. macOS has no public call that makes an identity from a key in memory, so this builds a
/// PKCS #12 container and imports it with kSecImportToMemoryOnly (macOS 15 and later). The importer
/// ignores a plain key bag, so the key goes in an encrypted one (PBES2: PBKDF2-HMAC-SHA256 and
/// AES-256-CBC; the AES comes from CommonCrypto because CryptoKit has no CBC). The password is
/// random and the container never leaves this function, so one PBKDF2 round is enough.
enum TLSIdentity {
    static func make(key: P256.Signing.PrivateKey, certificate: Data) throws -> SecIdentity {
        let password = UUID().uuidString
        var items: CFArray?
        let options: [String: Any] = [kSecImportExportPassphrase as String: password, kSecImportToMemoryOnly as String: true]
        let status = SecPKCS12Import(
            Data(try container(key: key, certificate: Array(certificate), password: password)) as CFData,
            options as CFDictionary, &items)
        guard status == errSecSuccess, let found = (items as? [[String: Any]])?.first?[kSecImportItemIdentity as String]
        else {
            throw PeerLinkError.identityUnavailable("証明書を読み込めません（\(status)）")
        }
        // A CF type: `as?` cannot fail for it, so the cast is unconditional.
        return found as! SecIdentity
    }

    private static let idData = "1.2.840.113549.1.7.1"

    private static func container(key: P256.Signing.PrivateKey, certificate: [UInt8], password: String) throws -> [UInt8] {
        let localKeyID = DER.sequence(DER.objectIdentifier("1.2.840.113549.1.9.21"), DER.set(DER.octetString([1])))
        let keyBag = DER.sequence(
            DER.objectIdentifier("1.2.840.113549.1.12.10.1.2"),  // pkcs8ShroudedKeyBag
            DER.explicit(0, try encryptedPrivateKey(key, password: password)),
            DER.set(localKeyID))
        let certificateBag = DER.sequence(
            DER.objectIdentifier("1.2.840.113549.1.12.10.1.3"),  // certBag
            DER.explicit(
                0, DER.sequence(DER.objectIdentifier("1.2.840.113549.1.9.22.1"), DER.explicit(0, DER.octetString(certificate)))),
            DER.set(localKeyID))
        let safeContents = DER.sequence(certificateBag, keyBag)
        let authenticatedSafe = DER.sequence(
            DER.sequence(DER.objectIdentifier(idData), DER.explicit(0, DER.octetString(safeContents))))
        let salt = SecureRandom.bytes(16)
        let mac = HMAC<SHA256>.authenticationCode(
            for: authenticatedSafe, using: SymmetricKey(data: macKey(password: password, salt: salt)))
        let macData = DER.sequence(
            DER.sequence(DER.sequence(DER.objectIdentifier("2.16.840.1.101.3.4.2.1"), DER.null), DER.octetString(Array(mac))),
            DER.octetString(salt),
            DER.integer(1))
        return DER.sequence(
            DER.integer(3), DER.sequence(DER.objectIdentifier(idData), DER.explicit(0, DER.octetString(authenticatedSafe))),
            macData)
    }

    /// The key's PKCS #8 form, encrypted with PBES2.
    private static func encryptedPrivateKey(_ key: P256.Signing.PrivateKey, password: String) throws -> [UInt8] {
        let salt = SecureRandom.bytes(16)
        let iv = SecureRandom.bytes(16)
        // PBKDF2 with one round: the first HMAC block is the whole 32-byte AES key.
        let aesKey = Array(HMAC<SHA256>.authenticationCode(for: salt + [0, 0, 0, 1], using: SymmetricKey(data: Data(password.utf8))))
        let plain = Array(key.derRepresentation)
        var encrypted = [UInt8](repeating: 0, count: plain.count + kCCBlockSizeAES128)
        var written = 0
        let status = CCCrypt(
            CCOperation(kCCEncrypt), CCAlgorithm(kCCAlgorithmAES), CCOptions(kCCOptionPKCS7Padding), aesKey, aesKey.count, iv,
            plain, plain.count, &encrypted, encrypted.count, &written)
        guard status == kCCSuccess else { throw PeerLinkError.identityUnavailable("鍵を包めません（\(status)）") }
        return DER.sequence(
            DER.sequence(
                DER.objectIdentifier("1.2.840.113549.1.5.13"),  // PBES2
                DER.sequence(
                    DER.sequence(
                        DER.objectIdentifier("1.2.840.113549.1.5.12"),  // PBKDF2
                        DER.sequence(
                            DER.octetString(salt), DER.integer(1),
                            DER.sequence(DER.objectIdentifier("1.2.840.113549.2.9"), DER.null))),  // HMAC-SHA256
                    DER.sequence(DER.objectIdentifier("2.16.840.1.101.3.4.1.42"), DER.octetString(iv)))),  // AES-256-CBC
            DER.octetString(Array(encrypted.prefix(written))))
    }

    /// The MAC key: PKCS #12's own derivation (RFC 7292 appendix B) with SHA-256, purpose 3, one round.
    private static func macKey(password: String, salt: [UInt8]) -> [UInt8] {
        let blockSize = 64
        let bmpPassword: [UInt8] = password.utf16.flatMap { unit -> [UInt8] in [UInt8(unit >> 8), UInt8(unit & 0xff)] } + [0, 0]
        func filled(_ bytes: [UInt8]) -> [UInt8] {
            let count = (bytes.count + blockSize - 1) / blockSize * blockSize
            return (0..<count).map { bytes[$0 % bytes.count] }
        }
        let diversifier = [UInt8](repeating: 3, count: blockSize)
        return Array(SHA256.hash(data: diversifier + filled(salt) + filled(bmpPassword)))
    }
}
