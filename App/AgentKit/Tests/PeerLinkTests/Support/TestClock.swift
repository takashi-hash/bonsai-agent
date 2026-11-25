import Foundation
import Synchronization

/// A clock the test moves by hand, for the pairing window's time limit.
final class TestClock: Sendable {
    private let current = Mutex(Date(timeIntervalSince1970: 1_800_000_000))

    var now: @Sendable () -> Date {
        { self.current.withLock { $0 } }
    }

    func advance(_ seconds: TimeInterval) {
        current.withLock { $0 += seconds }
    }
}
