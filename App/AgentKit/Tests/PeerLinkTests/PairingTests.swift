import Foundation
import Testing

@testable import PeerLink

/// Pairing two Macs over a channel: the codes, the commit-then-reveal check, and that nothing is
/// saved before both people confirmed.
struct PairingTests {
    /// Both screens show the same code; each Mac saves the other only once both confirmed.
    @Test func bothSidesShowTheSameCodeAndSaveEachOtherOnlyAfterBothConfirm() async throws {
        let a = try TestMac("Mac A")
        let b = try TestMac("Mac B")
        let (fromA, fromB) = a.channel(to: b)
        let (onA, onB) = try await pair(a, over: fromA, with: b, over: fromB)

        #expect(onA.code == onB.code)
        #expect(onA.code.count == 6 && onA.code.allSatisfy(\.isNumber))
        #expect(onA.peer.key == b.key && onB.peer.key == a.key)

        let confirmedOnA = Task { try await onA.confirm() }
        try await Task.sleep(for: .milliseconds(50))
        #expect(a.store.all.isEmpty)
        let savedOnB = try await onB.confirm()
        let savedOnA = try await confirmedOnA.value

        #expect(a.store.all == [savedOnA] && savedOnA.deviceID == b.identity.deviceID && savedOnA.name == "Mac B")
        #expect(b.store.all == [savedOnB] && savedOnB.deviceID == a.identity.deviceID)
        #expect(!a.window.isOpen && !b.window.isOpen)
    }

    /// The person on B saw a different code: A's confirmation fails (B's abort, or B already gone)
    /// and neither Mac saves anything.
    @Test func aRejectedCodeSavesNothingOnEitherSide() async throws {
        let a = try TestMac("Mac A")
        let b = try TestMac("Mac B")
        let (fromA, fromB) = a.channel(to: b)
        let (onA, onB) = try await pair(a, over: fromA, with: b, over: fromB)

        await onB.reject()
        await #expect(throws: PeerLinkError.self) { try await onA.confirm() }
        #expect(a.store.all.isEmpty && b.store.all.isEmpty)
    }

    /// Someone in the middle swaps B's key for its own: A would pin the wrong key, but the two
    /// screens show different codes, so the people stop it.
    @Test func aSwappedKeyChangesTheCode() async throws {
        let a = try TestMac("Mac A")
        let b = try TestMac("Mac B")
        let middle = try TestMac("Middle")
        let (fromA, towardA) = InMemoryPeerChannel.pair(a.key, middle.key)
        let (towardB, fromB) = InMemoryPeerChannel.pair(a.key, b.key)
        Relay.start(between: towardA, and: towardB) { message in
            guard case .offer(let deviceID, let name, let reveal) = message else { return message }
            return .offer(
                deviceID: deviceID, name: name,
                reveal: PairingReveal(identityKey: middle.key, agreementKey: reveal.agreementKey, nonce: reveal.nonce))
        }
        let (onA, onB) = try await pair(a, over: fromA, with: b, over: fromB)

        #expect(onA.peer.key == middle.key)
        #expect(onA.code != onB.code)
    }

    /// A reveal that is not what the initiator committed to ends the pairing on the responder.
    @Test func aRevealThatDoesNotMatchTheCommitmentIsRefused() async throws {
        let a = try TestMac("Mac A")
        let b = try TestMac("Mac B")
        let (fromA, towardA) = a.channel(to: b)
        let (towardB, fromB) = a.channel(to: b)
        Relay.start(between: towardA, and: towardB) { message in
            guard case .reveal(let reveal) = message else { return message }
            return .reveal(PairingReveal(identityKey: reveal.identityKey, agreementKey: reveal.agreementKey, nonce: Data(count: 32)))
        }
        let initiating = Task { try await Pairing.initiate(over: fromA, as: a.identity, named: a.name, store: a.store, window: a.window) }

        await #expect(throws: PeerLinkError.commitmentMismatch) {
            try await Pairing.respond(over: fromB, as: b.identity, named: b.name, store: b.store, window: b.window)
        }
        await #expect(throws: PeerLinkError.pairingAborted) { try await initiating.value.confirm() }
    }

    /// Confirming after the window's time is up sends and saves nothing, so the other side, which
    /// never gets the confirmation, saves nothing either.
    @Test func confirmingAfterTheWindowClosedSavesNothing() async throws {
        let clock = TestClock()
        let a = try TestMac("Mac A")
        let b = try TestMac("Mac B", window: PairingWindow(now: clock.now))
        let (fromA, fromB) = a.channel(to: b)
        let (onA, onB) = try await pair(a, over: fromA, with: b, over: fromB)

        clock.advance(PeerLimits.pairingWindow + 1)
        let confirmedOnA = Task { try await onA.confirm() }
        await #expect(throws: PeerLinkError.pairingClosed) { try await onB.confirm() }
        await #expect(throws: PeerLinkError.self) { try await confirmedOnA.value }
        #expect(a.store.all.isEmpty && b.store.all.isEmpty)
    }

    /// A known device that comes back with another key is named, so the person hears its key
    /// changed; confirming replaces the old pairing.
    @Test func aKnownDeviceWithANewKeyIsNamedAndReplaced() async throws {
        let a = try TestMac("Mac A")
        let b = try TestMac("Mac B")
        let earlier = PairedPeer(deviceID: a.identity.deviceID, name: "Mac A", key: try TestMac("old A").key, pairedAt: .distantPast)
        try b.store.add(earlier)
        let (fromA, fromB) = a.channel(to: b)
        let (onA, onB) = try await pair(a, over: fromA, with: b, over: fromB)

        #expect(onB.replaces == earlier && onA.replaces == nil)
        async let confirmedOnA = onA.confirm()
        let saved = try await onB.confirm()
        _ = try await confirmedOnA
        #expect(b.store.all == [saved] && saved.key == a.key)
    }

    private func pair(
        _ a: TestMac, over fromA: InMemoryPeerChannel, with b: TestMac, over fromB: InMemoryPeerChannel
    ) async throws -> (PairingCandidate, PairingCandidate) {
        try await withDeadline {
            async let onA = Pairing.initiate(over: fromA, as: a.identity, named: a.name, store: a.store, window: a.window)
            async let onB = Pairing.respond(over: fromB, as: b.identity, named: b.name, store: b.store, window: b.window)
            return try await (onA, onB)
        }
    }
}
