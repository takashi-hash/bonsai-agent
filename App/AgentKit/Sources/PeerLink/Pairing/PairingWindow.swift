import Foundation
import Synchronization

/// The time in which this Mac pairs, opened by its person: a time limit and a number of pairings that
/// may start in it. A pairing must also finish before the time is up, and the window closes once one
/// succeeds. Shared by the listener (which turns pairing connections away while it is closed) and
/// the pairing itself (which takes an attempt when it starts).
public final class PairingWindow: Sendable {
    private struct State {
        var closesAt: Date?
        var attemptsLeft = 0
    }

    private let state = Mutex(State())
    private let now: @Sendable () -> Date

    public convenience init() {
        self.init(now: { Date() })
    }

    /// - now: the clock; moved by hand in tests.
    init(now: @escaping @Sendable () -> Date) {
        self.now = now
    }

    /// Opens the window (again) for `seconds` and `attempts` pairings.
    public func open(for seconds: TimeInterval = PeerLimits.pairingWindow, attempts: Int = PeerLimits.pairingAttempts) {
        let closesAt = now().addingTimeInterval(seconds)
        state.withLock { $0 = State(closesAt: closesAt, attemptsLeft: attempts) }
    }

    public func close() {
        state.withLock { $0 = State() }
    }

    /// Whether the time is not up (attempts aside: a pairing that already started may finish).
    public var isOpen: Bool { secondsLeft > 0 }

    /// Seconds until the time is up; 0 when closed.
    var secondsLeft: TimeInterval {
        let now = now()
        return state.withLock { max(0, $0.closesAt?.timeIntervalSince(now) ?? 0) }
    }

    /// Takes one attempt for a pairing that is starting; false when the window is closed or its
    /// attempts are used.
    func admit() -> Bool {
        let open = isOpen
        return state.withLock { state in
            guard open, state.attemptsLeft > 0 else { return false }
            state.attemptsLeft -= 1
            return true
        }
    }
}
