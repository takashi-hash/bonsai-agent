import Foundation
import Synchronization

/// The Macs this one paired with, saved in the key store as one list. Unpairing works from one side
/// alone: this Mac stops accepting the other's key at once; the other Mac keeps its entry until its
/// person removes it, but can no longer get through.
public final class PeerStore: Sendable {
    /// What this Mac knows about a device id and key that someone presented.
    enum Recognition: Equatable {
        case paired(PairedPeer)
        /// The device id is known, the key is not: warn, and do not accept.
        case keyChanged(PairedPeer)
        case unknown
    }

    private let store: any KeyStore
    private let peers: Mutex<[PairedPeer]>

    public init(store: any KeyStore) throws {
        self.store = store
        let saved = try store.data(for: Self.storeName)
        peers = Mutex(try saved.map { try JSONDecoder().decode([PairedPeer].self, from: $0) } ?? [])
    }

    public var all: [PairedPeer] {
        peers.withLock { $0 }
    }

    func peer(with key: PeerKey) -> PairedPeer? {
        peers.withLock { $0.first { $0.key == key } }
    }

    /// The key decides; the device id only names whom to warn about.
    func recognize(deviceID: String, key: PeerKey) -> Recognition {
        if let peer = peer(with: key) { return .paired(peer) }
        return peers.withLock { $0.first { $0.deviceID == deviceID } }.map { .keyChanged($0) } ?? .unknown
    }

    /// Adds a peer after both sides confirmed, replacing an earlier pairing with the same device.
    func add(_ peer: PairedPeer) throws {
        try update { $0 = $0.filter { $0.deviceID != peer.deviceID && $0.key != peer.key } + [peer] }
    }

    /// Forgets a peer on this side, with what this side's person chose for it.
    public func unpair(_ deviceID: String) throws {
        try update { $0.removeAll { $0.deviceID == deviceID } }
    }

    /// Sets whether the answers to a peer's requests go back without the person confirming them.
    public func setReturnsWithoutConfirmation(_ on: Bool, for deviceID: String) throws {
        try update { list in
            for index in list.indices where list[index].deviceID == deviceID { list[index].returnsWithoutConfirmation = on }
        }
    }

    static let storeName = "paired-peers"

    /// Changes the list and saves it; when saving fails, the list stays as it was.
    private func update(_ change: (inout [PairedPeer]) -> Void) throws {
        try peers.withLock { list in
            var changed = list
            change(&changed)
            try store.save(JSONEncoder().encode(changed), for: Self.storeName)
            list = changed
        }
    }
}
