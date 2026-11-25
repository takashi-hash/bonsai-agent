import Synchronization

/// What pieces of work did, in order, for tests of work that runs in tasks of its own.
final class WorkLog: Sendable {
    private let lines = Mutex<[String]>([])

    var all: [String] { lines.withLock { $0 } }

    func add(_ line: String) {
        lines.withLock { $0.append(line) }
    }

    /// Returns once `line` is in the log (or after many tries, for the test to fail on what it sees).
    func waitFor(_ line: String) async {
        for _ in 0..<10_000 where !all.contains(line) {
            await Task.yield()
        }
    }
}
