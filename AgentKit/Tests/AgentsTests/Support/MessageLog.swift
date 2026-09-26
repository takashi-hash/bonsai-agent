import Synchronization

/// Keeps the messages a stand-in model was asked, in order.
final class MessageLog: Sendable {
    private let lines = Mutex<[String]>([])

    var all: [String] { lines.withLock { $0 } }

    func add(_ message: String) {
        lines.withLock { $0.append(message) }
    }
}
