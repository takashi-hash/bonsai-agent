import Synchronization

/// A continuation that Network.framework's callbacks resume once, whichever comes first (ready,
/// failed, a time limit); later calls do nothing.
final class OneShot<Value: Sendable>: Sendable {
    private let continuation: Mutex<CheckedContinuation<Value, any Error>?>

    init(_ continuation: CheckedContinuation<Value, any Error>) {
        self.continuation = Mutex(continuation)
    }

    var isWaiting: Bool { continuation.withLock { $0 != nil } }

    func resume(with result: Result<Value, PeerLinkError>) {
        continuation.withLock { $0.take() }?.resume(with: result)
    }
}
