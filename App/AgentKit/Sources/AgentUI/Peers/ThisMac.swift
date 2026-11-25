import PeerLink

/// This Mac as it pairs: its identity, the Macs it paired with, and the name the other Mac shows.
struct ThisMac: Sendable {
    let identity: DeviceIdentity
    let store: PeerStore
    let name: String
}
