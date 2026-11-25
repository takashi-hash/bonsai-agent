import Foundation
import Network
import Observation
import PeerLink

/// One pairing as the settings follow it (PairingState), in either direction: this Mac waits to
/// be found (its window open for 3 minutes), or it looks for the other Mac nearby or at a typed
/// address. Then both people compare the code, and the pairing is saved only when both said it
/// matches (PairingCandidate). One pairing at a time; starting another ends the one under way.
@MainActor
@Observable
final class PairingFlow {
    private(set) var state: PairingState = .idle

    /// This Mac's window, shared with the listener: open while another Mac may pair with it.
    @ObservationIgnored let window: PairingWindow
    @ObservationIgnored private let network: PeerNetwork
    /// Told about each pairing both people confirmed (PeerService updates its list).
    @ObservationIgnored var paired: (PairedPeer) -> Void = { _ in }
    /// The pairing whose code is shown, until the person answers.
    @ObservationIgnored private var candidate: PairingCandidate?
    @ObservationIgnored private var work: Task<Void, Never>?

    init(network: PeerNetwork, window: PairingWindow = PairingWindow()) {
        self.network = network
        self.window = window
    }

    /// Opens this Mac's window (PeerLimits.pairingWindow): another Mac's 「近くの Mac とペアリング」
    /// can find it until then.
    func beFound(port: UInt16) {
        close()
        window.open()
        state = .waiting(.toBeFound(closesAt: .now + PeerLimits.pairingWindow, addresses: network.addresses(port)))
        work = Task {
            try? await Task.sleep(for: .seconds(PeerLimits.pairingWindow))
            if !Task.isCancelled { fail(.timeRanOut) }
        }
    }

    /// A Mac that wants to pair connected: answered only while this Mac waits to be found and no
    /// other pairing has started. `name` is the one the other Mac shows.
    func respond(over channel: any PeerChannel, as me: ThisMac, named name: String) {
        guard case .waiting(.toBeFound) = state else { return channel.close() }
        state = .waiting(.connecting)
        let window = window
        pair { try await Pairing.respond(over: channel, as: me.identity, named: name, store: me.store, window: window) }
    }

    /// Looks for a Mac nearby whose window is open (NearbySearch).
    func searchNearby(as me: ThisMac, named name: String) {
        close()
        state = .waiting(.searching)
        let search = NearbySearch()
        let endpoints = network.browse()
        pair { try await search.run(endpoints) { try await self.initiate($0, as: me, named: name) } }
    }

    /// Pairs with the Mac at the address the person typed ("IP アドレス:ポート").
    func connect(to typed: String, as me: ThisMac, named name: String) {
        close()
        guard let endpoint = TypedAddress.endpoint(typed) else { return fail(.badAddress) }
        state = .waiting(.connecting)
        pair { try await self.initiate(endpoint, as: me, named: name) }
    }

    /// The person said the codes match: saved once the other Mac's person says so too.
    func confirm() {
        guard case .codeShown(let code, let peerName, _) = state, let candidate else { return }
        state = .confirming(code: code, peerName: peerName)
        work = Task {
            do {
                let peer = try await candidate.confirm()
                self.candidate = nil
                paired(peer)
                if !Task.isCancelled { state = .confirmed(peerName: peer.name) }
            } catch PeerLinkError.closed {
                // The other Mac ended the pairing (its person said the codes differ, or closed it)
                // and closed the connection before its abort was read.
                if !Task.isCancelled { fail(.codesDiffered) }
            } catch {
                if !Task.isCancelled { fail(PeerProblem(error)) }
            }
        }
    }

    /// The person said the codes differ: the other Mac is told, nothing is saved.
    func reject() {
        guard case .codeShown = state, let candidate else { return }
        self.candidate = nil
        state = .rejected
        window.close()
        work = Task { await candidate.reject() }
    }

    /// Back to the start: a pairing under way ends (the other Mac is told) and the window closes.
    func close() {
        work?.cancel()
        work = nil
        if let candidate { Task { await candidate.reject() } }
        candidate = nil
        window.close()
        state = .idle
    }

    private func initiate(_ endpoint: NWEndpoint, as me: ThisMac, named name: String) async throws -> PairingCandidate {
        let channel = try await network.dialToPair(endpoint, me.identity, me.store)
        return try await Pairing.initiate(over: channel, as: me.identity, named: name, store: me.store)
    }

    /// Runs `find` until there is a code to show.
    private func pair(_ find: @escaping () async throws -> PairingCandidate) {
        work?.cancel()
        work = Task {
            do {
                let found = try await find()
                guard !Task.isCancelled else { return await found.reject() }
                candidate = found
                state = .codeShown(code: found.code, peerName: found.peer.name, replacing: found.replaces?.name)
            } catch {
                if !Task.isCancelled { fail(PeerProblem(error)) }
            }
        }
    }

    private func fail(_ problem: PeerProblem) {
        state = .failed(problem)
        candidate = nil
        window.close()
    }
}
