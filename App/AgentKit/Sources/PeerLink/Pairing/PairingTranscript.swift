import CryptoKit
import Foundation

/// What both Macs compute from one pairing, identically when nobody stood in the middle.
/// - `hash` (T): SHA-256 over the protocol version, then each side's device id, name, long-term
///   key, X25519 key and nonce, the initiator's first (the order carries the roles). Each field is
///   prefixed with its length.
/// - `code`: the first 8 bytes of HKDF(T, "sas") as a big-endian UInt64, mod 10^6, six digits shown
///   on both screens. Someone in the middle has a one-in-a-million chance of making them agree.
/// - `confirmation`: an HMAC that each side sends once its person said the codes match, keyed by
///   HKDF over the X25519 secret with salt T and label "pin-confirm-v1". It proves the other side
///   holds the same transcript and secret, not just the same six digits.
struct PairingTranscript {
    struct Side {
        let deviceID: String
        let name: String
        let reveal: PairingReveal
    }

    enum Role: String {
        case initiator, responder
    }

    let hash: Data

    init(initiator: Side, responder: Side) {
        var bytes = Data("bonsai-pair-v1".utf8)
        for side in [initiator, responder] {
            for field in [
                Data(side.deviceID.utf8), Data(side.name.utf8), side.reveal.identityKey.x963, side.reveal.agreementKey,
                side.reveal.nonce,
            ] {
                bytes += withUnsafeBytes(of: UInt32(field.count).bigEndian) { Data($0) } + field
            }
        }
        hash = Data(SHA256.hash(data: bytes))
    }

    var code: String {
        let derived = HKDF<SHA256>.deriveKey(
            inputKeyMaterial: SymmetricKey(data: hash), info: Data("sas".utf8), outputByteCount: 8)
        let number = derived.withUnsafeBytes { $0.reduce(UInt64(0)) { $0 << 8 | UInt64($1) } }
        return String(format: "%06llu", number % 1_000_000)
    }

    /// The HMAC that `role` sends to confirm.
    func confirmation(by role: Role, secret: SharedSecret) -> Data {
        Data(HMAC<SHA256>.authenticationCode(for: Data("confirm-\(role.rawValue)".utf8), using: key(secret)))
    }

    func isValid(_ confirmation: Data, by role: Role, secret: SharedSecret) -> Bool {
        HMAC<SHA256>.isValidAuthenticationCode(confirmation, authenticating: Data("confirm-\(role.rawValue)".utf8), using: key(secret))
    }

    private func key(_ secret: SharedSecret) -> SymmetricKey {
        secret.hkdfDerivedSymmetricKey(using: SHA256.self, salt: hash, sharedInfo: Data("pin-confirm-v1".utf8), outputByteCount: 32)
    }
}
