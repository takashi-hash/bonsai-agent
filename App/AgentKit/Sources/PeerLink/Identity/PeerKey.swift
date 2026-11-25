import CryptoKit
import Foundation
import Security

/// A Mac's long-term public key (P-256, in its X9.63 bytes) as pairing confirms it and TLS checks
/// it. Macs are told apart by this key, never by a Bonjour name. Decoding refuses bytes that are not
/// a point on the curve.
public struct PeerKey: Hashable, Sendable, Codable {
    let x963: Data

    init(_ key: P256.Signing.PublicKey) {
        x963 = key.x963Representation
    }

    init(x963: Data) throws {
        guard (try? P256.Signing.PublicKey(x963Representation: x963)) != nil else {
            throw PeerLinkError.malformedMessage("P-256 の公開鍵ではありません")
        }
        self.x963 = x963
    }

    /// The key in a certificate the other Mac showed in the handshake.
    init(certificate: SecCertificate) throws {
        guard let key = SecCertificateCopyKey(certificate), let bytes = SecKeyCopyExternalRepresentation(key, nil) else {
            throw PeerLinkError.malformedMessage("証明書に鍵がありません")
        }
        try self.init(x963: bytes as Data)
    }

    public init(from decoder: any Decoder) throws {
        try self.init(x963: decoder.singleValueContainer().decode(Data.self))
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(x963)
    }
}
