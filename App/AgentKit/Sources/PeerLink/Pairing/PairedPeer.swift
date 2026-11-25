import Foundation

/// A Mac this one paired with: what both people confirmed, and what this side's person chose for
/// it, kept until this side unpairs.
public struct PairedPeer: Codable, Hashable, Sendable {
    public let deviceID: String
    /// The name the other Mac gave when pairing (its own text: shown, never interpreted).
    public let name: String
    /// The pinned key: the only thing a connection is accepted by.
    public let key: PeerKey
    public let pairedAt: Date
    /// Whether the answers to its requests go back without this side's person confirming them
    /// (Settings; off when paired). Kept in the entry, so unpairing and erasing the keys take it too,
    /// and pairing again starts with it off.
    public internal(set) var returnsWithoutConfirmation = false
}

extension PairedPeer {
    /// Reads entries saved before `returnsWithoutConfirmation` existed as off.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        deviceID = try container.decode(String.self, forKey: .deviceID)
        name = try container.decode(String.self, forKey: .name)
        key = try container.decode(PeerKey.self, forKey: .key)
        pairedAt = try container.decode(Date.self, forKey: .pairedAt)
        returnsWithoutConfirmation = try container.decodeIfPresent(Bool.self, forKey: .returnsWithoutConfirmation) ?? false
    }
}
