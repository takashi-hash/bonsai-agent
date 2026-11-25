public import Foundation
import Observation
public import PeerLink

/// The person's other Macs, for the app's whole life: this Mac's identity and the Macs it paired
/// with (in `keys`, the keychain in the app), with whether each one's requests go back without
/// confirmation, listening for them while 「ほかの Mac とつなぐ」 is on, and pairing (PairingFlow).
/// The switch and this Mac's name are kept in the preferences. The keys are read the first time
/// the switch is on, not at launch: after an ad hoc rebuild macOS asks before the app may read
/// them, and a person who never connects should not be asked.
///
/// What the listener lets in goes three ways: a pairing to PairingFlow, a paired Mac that came back
/// with another key to `keyChanges` (a warning), and a paired Mac's session to `sessions`. The
/// requests this Mac sends dial out with its identity (`makeDialer`).
@MainActor
@Observable
public final class PeerService {
    static let onKey = "peersOn"
    static let nameKey = "peerName"

    /// 「ほかの Mac とつなぐ」: listening (or about to) while true.
    private(set) var isOn: Bool
    /// This Mac's name as the other Mac shows it when pairing.
    var name: String {
        didSet { save(name.isEmpty ? nil : name, for: Self.nameKey) }
    }
    /// The name used while `name` is empty: the computer's name.
    let defaultName: String
    /// The Macs this one paired with, as the keys say (empty until the switch was first on).
    public private(set) var pairedPeers: [PairedPeer] = []
    /// Paired Macs that tried to connect with another key: turned away until paired again.
    private(set) var keyChanges: [PairedPeer] = []
    /// Why the switch went off again (the local network not allowed, the keychain not usable), or
    /// why unpairing failed.
    private(set) var problem: PeerProblem?
    /// The listener's port while it listens; pairing needs it.
    private(set) var port: UInt16?
    let pairing: PairingFlow
    /// Paired Macs' sessions, as the listener lets them in, until the app quits. Whoever reads them
    /// owns each channel: it stays open after the switch goes off.
    public let sessions: AsyncStream<(channel: any PeerChannel, peer: PairedPeer)>
    /// Runs each time the switch is on and the keys are read: the requests waiting to go may dial
    /// now (RequestClient.dialNow).
    @ObservationIgnored public var peersReady: @MainActor () -> Void = {}

    @ObservationIgnored private let sessionsContinuation: AsyncStream<(channel: any PeerChannel, peer: PairedPeer)>.Continuation
    @ObservationIgnored private let keys: any KeyStore
    @ObservationIgnored private let network: PeerNetwork
    @ObservationIgnored private let defaults: UserDefaults
    /// Reading (or making) the identity and the paired Macs: once, shared by every switch-on.
    @ObservationIgnored private var loading: Task<Link, any Error>?
    @ObservationIgnored private var link: Link?
    @ObservationIgnored private var listener: PeerNetwork.Listening?
    @ObservationIgnored private var listening: Task<Void, Never>?

    public init(keys: any KeyStore, defaultName: String, network: PeerNetwork = .live, defaults: UserDefaults = .standard) {
        self.keys = keys
        self.defaultName = defaultName
        self.network = network
        self.defaults = defaults
        isOn = defaults.bool(forKey: Self.onKey)
        name = defaults.string(forKey: Self.nameKey) ?? ""
        pairing = PairingFlow(network: network)
        (sessions, sessionsContinuation) = AsyncStream.makeStream()
        pairing.paired = { [weak self] peer in self?.didPair(peer) }
    }

    /// At launch: listens when the person left the switch on.
    public func start() {
        if isOn { listen() }
    }

    func turn(_ on: Bool) {
        guard on != isOn else { return }
        isOn = on
        save(on, for: Self.onKey)
        if on { listen() } else { stopListening() }
    }

    /// The paired Macs this Mac may send requests to: none while the switch is off (nothing goes
    /// to other Macs then), nor before it was first on (the keys are read then).
    public var peersToAsk: [PairedPeer] {
        isOn ? pairedPeers : []
    }

    /// What dials the paired Macs for the requests this Mac sends (`peersToAsk`): the endpoints
    /// Bonjour finds, and a session connection as this Mac.
    public func makeDialer() -> PeerDialer {
        PeerDialer(
            peers: { [weak self] in self?.peersToAsk ?? [] }, browse: network.browse,
            connect: { [weak self] endpoint, peer in
                guard let self, let link else { throw PeerLinkError.notPaired }
                return try await network.dialSession(endpoint, peer, link.identity, link.store)
            })
    }

    /// Opens this Mac's window, for another Mac to find it.
    func beFound() {
        guard let port else { return }
        pairing.beFound(port: port)
    }

    /// Looks for a Mac nearby whose window is open.
    func pairNearby() {
        guard let thisMac else { return }
        pairing.searchNearby(as: thisMac)
    }

    /// Pairs with the Mac at a typed "IP アドレス:ポート".
    func pair(at address: String) {
        guard let thisMac else { return }
        pairing.connect(to: address, as: thisMac)
    }

    /// Forgets a paired Mac on this side: its connections are turned away from now on.
    func unpair(_ peer: PairedPeer) {
        guard let store = link?.store else { return }
        do {
            try store.unpair(peer.deviceID)
            pairedPeers = store.all
            keyChanges.removeAll { $0.deviceID == peer.deviceID }
        } catch {
            problem = PeerProblem(error)
        }
    }

    /// 「この Mac からの依頼は確認せずに返す」 for a paired Mac: counts for its requests whose runs
    /// answer from now on.
    func setReturnsWithoutConfirmation(_ on: Bool, for peer: PairedPeer) {
        guard let store = link?.store else { return }
        do {
            try store.setReturnsWithoutConfirmation(on, for: peer.deviceID)
            pairedPeers = store.all
        } catch {
            problem = PeerProblem(error)
        }
    }

    func dismissKeyChange(of peer: PairedPeer) {
        keyChanges.removeAll { $0.deviceID == peer.deviceID }
    }

    private struct Link: Sendable {
        let identity: DeviceIdentity
        let store: PeerStore
    }

    private var thisMac: ThisMac? {
        link.map { ThisMac(identity: $0.identity, store: $0.store, name: name.isEmpty ? defaultName : name) }
    }

    private func listen() {
        problem = nil
        listening = Task {
            do {
                let link = try await loadLink()
                peersReady()
                let started = try await network.listen(link.identity, link.store, pairing.window)
                guard !Task.isCancelled else { return started.stop() }
                listener = started
                port = started.port
                for await incoming in started.incoming { route(incoming) }
            } catch {
                guard !Task.isCancelled else { return }
                isOn = false
                save(false, for: Self.onKey)
                problem = PeerProblem(error)
            }
        }
    }

    private func stopListening() {
        listening?.cancel()
        listening = nil
        listener?.stop()
        listener = nil
        port = nil
        pairing.close()
    }

    private func route(_ incoming: PeerListener.Incoming) {
        switch incoming {
        case .pairing(let channel):
            guard let thisMac else { return channel.close() }
            pairing.respond(over: channel, as: thisMac)
        case .keyChanged(let peer):
            if !keyChanges.contains(where: { $0.deviceID == peer.deviceID }) { keyChanges.append(peer) }
        case .session(let channel, let peer):
            sessionsContinuation.yield((channel, peer))
        }
    }

    private func didPair(_ peer: PairedPeer) {
        pairedPeers = link?.store.all ?? []
        keyChanges.removeAll { $0.deviceID == peer.deviceID }
    }

    /// The identity and the paired Macs, read off the main thread (the keychain may ask the person).
    private func loadLink() async throws -> Link {
        let keys = keys
        let task = loading ?? Task.detached { Link(identity: try DeviceIdentity.loadOrCreate(in: keys), store: try PeerStore(store: keys)) }
        loading = task
        do {
            let loaded = try await task.value
            link = loaded
            pairedPeers = loaded.store.all
            return loaded
        } catch {
            loading = nil
            throw error
        }
    }

    private func save(_ value: Any?, for key: String) {
        defaults.set(value, forKey: key)
    }
}
