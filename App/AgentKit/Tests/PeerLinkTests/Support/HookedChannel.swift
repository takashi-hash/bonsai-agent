import Foundation
import Synchronization

@testable import PeerLink

/// A channel end that runs `beforeFirstSend` once, just before its first frame goes out: lets a test
/// change something between the steps of one send.
final class HookedChannel: PeerChannel {
    private let inner: InMemoryPeerChannel
    private let hook: Mutex<(@Sendable () -> Void)?>

    init(_ inner: InMemoryPeerChannel, beforeFirstSend: @escaping @Sendable () -> Void) {
        self.inner = inner
        hook = Mutex(beforeFirstSend)
    }

    var remoteKey: PeerKey { inner.remoteKey }

    func send(_ frame: Data) async throws {
        hook.withLock { $0.take() }?()
        try await inner.send(frame)
    }

    func receive() async throws -> Data? {
        try await inner.receive()
    }

    func close() {
        inner.close()
    }
}
