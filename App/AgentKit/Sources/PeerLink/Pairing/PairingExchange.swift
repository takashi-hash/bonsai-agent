import Foundation

/// One pairing's frames on its channel, inside the window's time: the channel is closed when the
/// time runs out, and a receive cut short that way says so (`pairingClosed`).
struct PairingExchange: Sendable {
    private let channel: any PeerChannel
    private let window: PairingWindow
    private let watchdog: Task<Void, Never>

    /// Takes an attempt from `window`; throws `pairingClosed` (and closes the channel) when none is left.
    init(channel: any PeerChannel, window: PairingWindow) throws {
        guard window.admit() else {
            channel.close()
            throw PeerLinkError.pairingClosed
        }
        let secondsLeft = window.secondsLeft
        self.channel = channel
        self.window = window
        watchdog = Task {
            try? await Task.sleep(for: .seconds(secondsLeft))
            channel.close()
        }
    }

    /// The key the other side showed in the TLS handshake, which it must also pair with.
    var remoteKey: PeerKey { channel.remoteKey }

    func send(_ message: PairingMessage) async throws {
        try await channel.send(JSONEncoder().encode(message))
    }

    /// The next message; the other side's abort is thrown as `pairingAborted`.
    func receive() async throws -> PairingMessage {
        guard let frame = try await channel.receive() else {
            throw window.isOpen ? PeerLinkError.closed : PeerLinkError.pairingClosed
        }
        let message: PairingMessage
        do {
            message = try JSONDecoder().decode(PairingMessage.self, from: frame)
        } catch {
            throw PeerLinkError.malformedMessage("ペアリングのメッセージではありません")
        }
        if case .abort = message { throw PeerLinkError.pairingAborted }
        return message
    }

    /// Tells the other side this pairing ends here, then closes.
    func abort() async {
        try? await send(.abort)
        finish()
    }

    /// Closes the channel: a pairing connection carries nothing else.
    func finish() {
        watchdog.cancel()
        channel.close()
    }
}
