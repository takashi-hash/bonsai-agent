import CryptoKit
import Foundation
import Testing

@testable import PeerLink

/// The code both screens show. Two Macs with different app versions must still compute the same
/// six digits, so the derivation is pinned to a value computed outside Swift (Python's hashlib and
/// hmac, from the same fields).
struct PairingTranscriptTests {
    @Test func theCodeIsDerivedTheSameWayEveryTime() throws {
        let transcript = PairingTranscript(
            initiator: try side("A0000000-0000-0000-0000-000000000001", "Mac A", key: 0x01, agreement: 0xA1, nonce: 0xA2),
            responder: try side("B0000000-0000-0000-0000-000000000002", "Mac B", key: 0x02, agreement: 0xB1, nonce: 0xB2))

        #expect(transcript.hash.map { String(format: "%02x", $0) }.joined() == "03c83da54eb2e9b4f88186c8266ba139416cf93e3310204d9a85706930cc3731")
        #expect(transcript.code == "377806")
    }

    private func side(_ deviceID: String, _ name: String, key: UInt8, agreement: UInt8, nonce: UInt8) throws -> PairingTranscript.Side {
        let privateKey = try P256.Signing.PrivateKey(rawRepresentation: Data(repeating: key, count: 32))
        return PairingTranscript.Side(
            deviceID: deviceID, name: name,
            reveal: PairingReveal(
                identityKey: PeerKey(privateKey.publicKey), agreementKey: Data(repeating: agreement, count: 32),
                nonce: Data(repeating: nonce, count: 32)))
    }
}
