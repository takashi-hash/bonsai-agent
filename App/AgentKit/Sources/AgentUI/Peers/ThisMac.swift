import PeerLink

/// This Mac as it connects and pairs: its identity and the Macs it paired with (PeerService reads
/// both from the keys). The name pairing shows goes with each pairing, as the person may change it.
struct ThisMac: Sendable {
    let identity: DeviceIdentity
    let store: PeerStore
}
