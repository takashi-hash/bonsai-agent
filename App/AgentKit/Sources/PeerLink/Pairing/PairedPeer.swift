import Foundation

/// A Mac this one paired with: what both people confirmed, kept until this side unpairs.
public struct PairedPeer: Codable, Hashable, Sendable {
    public let deviceID: String
    /// The name the other Mac gave when pairing (its own text: shown, never interpreted).
    public let name: String
    /// The pinned key: the only thing a connection is accepted by.
    public let key: PeerKey
    public let pairedAt: Date
}
