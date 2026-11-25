import Foundation
import Testing

@testable import PeerLink

/// When pairing may start: only after the person opened the window, until its time is up, and no
/// more often than its attempts allow.
struct PairingWindowTests {
    @Test func pairingStartsOnlyWhileTheWindowIsOpenAndHasAttemptsLeft() {
        let clock = TestClock()
        let window = PairingWindow(now: clock.now)
        #expect(!window.admit())

        window.open(for: 60, attempts: 2)
        #expect(window.admit())
        #expect(window.admit())
        #expect(!window.admit())
        #expect(window.isOpen)

        window.open(for: 60, attempts: 2)
        clock.advance(61)
        #expect(!window.isOpen && !window.admit())

        window.open(for: 60, attempts: 2)
        window.close()
        #expect(!window.isOpen && !window.admit())
    }
}
