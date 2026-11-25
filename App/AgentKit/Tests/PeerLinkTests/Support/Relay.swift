import Foundation

@testable import PeerLink

/// Stands between two channel ends and passes pairing messages both ways, changing them with
/// `alter` on the way: someone on the network path. When either side ends, so does the other.
enum Relay {
    static func start(
        between left: InMemoryPeerChannel, and right: InMemoryPeerChannel,
        alter: @escaping @Sendable (PairingMessage) -> PairingMessage
    ) {
        forward(from: left, to: right, alter)
        forward(from: right, to: left, alter)
    }

    private static func forward(
        from source: InMemoryPeerChannel, to target: InMemoryPeerChannel, _ alter: @escaping @Sendable (PairingMessage) -> PairingMessage
    ) {
        Task {
            while let frame = try? await source.receive(),
                let message = try? JSONDecoder().decode(PairingMessage.self, from: frame),
                let altered = try? JSONEncoder().encode(alter(message)),
                (try? await target.send(altered)) != nil
            {}
            target.close()
        }
    }
}
