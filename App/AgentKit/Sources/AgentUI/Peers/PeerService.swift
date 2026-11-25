import Foundation
public import Observation
public import PeerLink

/// The person's other Macs, for the app's whole life: this Mac's identity and the Macs it paired
/// with, and which of them have their requests go back without confirmation (all in `keys`, the
/// keychain in the app), listening for them while 「ほかの Mac とつなぐ」 is on, and pairing (PairingFlow).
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
    /// The paired Macs whose requests go back without confirmation, by device id
    /// (ReturnsWithoutConfirmation; empty until the switch was first on).
    public private(set) var returnsWithoutConfirmation: Set<String> = []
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
    /// Reading (or making) this Mac's identity, the Macs it paired with and the choice for them:
    /// once, shared by every switch-on.
    @ObservationIgnored private var loading: Task<Link, any Error>?
    @ObservationIgnored private var link: Link?
    @ObservationIgnored private var listener: PeerNetwork.Listening?
    @ObservationIgnored private var listening: Task<Void, Never>?

    /// - keys: where this Mac's identity, the paired Macs and the choice for them are kept.
    /// - defaultName: the name pairing shows while the person gives none.
    public convenience init(keys: any KeyStore, defaultName: String) {
        self.init(keys: keys, defaultName: defaultName, network: .live, defaults: .standard)
    }

    /// - network: the listener, browser and dialing; stand-ins in tests.
    /// - defaults: where the switch and the name are kept; a suite of their own in tests.
    init(keys: any KeyStore, defaultName: String, network: PeerNetwork, defaults: UserDefaults) {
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
                guard let self, let me = link?.me else { throw PeerLinkError.notPaired }
                return try await network.dialSession(endpoint, peer, me.identity, me.store)
            })
    }

    /// Opens this Mac's window, for another Mac to find it.
    func beFound() {
        guard let port else { return }
        pairing.beFound(port: port)
    }

    /// Looks for a Mac nearby whose window is open.
    func pairNearby() {
        guard let me = link?.me else { return }
        pairing.searchNearby(as: me, named: shownName)
    }

    /// Pairs with the Mac at a typed "IP アドレス:ポート".
    func pair(at address: String) {
        guard let me = link?.me else { return }
        pairing.connect(to: address, as: me, named: shownName)
    }

    /// Forgets a paired Mac on this side, with what the person chose for it: its connections are
    /// turned away from now on.
    func unpair(_ peer: PairedPeer) {
        guard let link else { return }
        do {
            // The choice goes first, so a pairing that a failure leaves behind has it off.
            try setReturnsWithoutConfirmation(false, for: peer.deviceID, in: link)
            try link.me.store.unpair(peer.deviceID)
            pairedPeers = link.me.store.all
            keyChanges.removeAll { $0.deviceID == peer.deviceID }
        } catch {
            problem = PeerProblem(error)
        }
    }

    /// 「この Mac からの依頼は確認せずに返す」 for a paired Mac: counts for its requests whose runs
    /// answer from now on.
    func setReturnsWithoutConfirmation(_ on: Bool, for peer: PairedPeer) {
        guard let link else { return }
        do {
            try setReturnsWithoutConfirmation(on, for: peer.deviceID, in: link)
        } catch {
            problem = PeerProblem(error)
        }
    }

    func dismissKeyChange(of peer: PairedPeer) {
        keyChanges.removeAll { $0.deviceID == peer.deviceID }
    }

    /// What the keys hold: this Mac with the Macs it paired with, and the choice for them.
    private struct Link: Sendable {
        let me: ThisMac
        let returns: ReturnsWithoutConfirmation
    }

    private func setReturnsWithoutConfirmation(_ on: Bool, for deviceID: String, in link: Link) throws {
        try link.returns.set(on, for: deviceID)
        returnsWithoutConfirmation = link.returns.all
    }

    /// The name the other Mac shows when pairing: the person's, or the computer's.
    private var shownName: String {
        name.isEmpty ? defaultName : name
    }

    private func listen() {
        problem = nil
        listening = Task {
            do {
                let link = try await loadLink()
                peersReady()
                let started = try await network.listen(link.me.identity, link.me.store, pairing.window)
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
            guard let me = link?.me else { return channel.close() }
            pairing.respond(over: channel, as: me, named: shownName)
        case .keyChanged(let peer):
            if !keyChanges.contains(where: { $0.deviceID == peer.deviceID }) { keyChanges.append(peer) }
        case .session(let channel, let peer):
            sessionsContinuation.yield((channel, peer))
        }
    }

    /// A pairing both people confirmed, perhaps again with a Mac paired before: it starts with its
    /// answers confirmed.
    private func didPair(_ peer: PairedPeer) {
        pairedPeers = link?.me.store.all ?? []
        keyChanges.removeAll { $0.deviceID == peer.deviceID }
        guard let link else { return }
        do {
            try setReturnsWithoutConfirmation(false, for: peer.deviceID, in: link)
        } catch {
            problem = PeerProblem(error)
        }
    }

    /// The identity, the paired Macs and the choice for them, read off the main thread (the keychain
    /// may ask the person).
    private func loadLink() async throws -> Link {
        let keys = keys
        let task =
            loading
            ?? Task.detached {
                Link(
                    me: ThisMac(identity: try DeviceIdentity.loadOrCreate(in: keys), store: try PeerStore(store: keys)),
                    returns: try ReturnsWithoutConfirmation(store: keys))
            }
        loading = task
        do {
            let loaded = try await task.value
            link = loaded
            pairedPeers = loaded.me.store.all
            returnsWithoutConfirmation = loaded.returns.all
            return loaded
        } catch {
            loading = nil
            throw error
        }
    }

    private func save(_ value: Any?, for key: String) {
        defaults.set(value, forKey: key)
    }

    /// Whether anything for other Macs is in `keys`: PeerLink's items (this Mac's identity and the
    /// Macs it paired with) or which Macs answer without confirmation. Looking, not reading (the
    /// keychain does not ask for that). For erasing the app's data.
    public static func keysExist(in keys: any KeyStore) throws -> Bool {
        try PeerLinkItems.exist(in: keys) || keys.contains(ReturnsWithoutConfirmation.storeName)
    }

    /// Removes them all: the next time this Mac connects it makes a new identity, and every Mac must
    /// be paired again.
    public static func removeKeys(from keys: any KeyStore) throws {
        try PeerLinkItems.remove(from: keys)
        try keys.remove(ReturnsWithoutConfirmation.storeName)
    }
}
