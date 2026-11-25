import Foundation
import Network
import PeerLink

/// Finds the Mac to pair with among those Bonjour shows, which all share one name (this Mac's own
/// listener among them): tries each with a pairing connection, and again every few seconds (the
/// other person may open their window after this one started), until one pairs. A Mac whose window
/// is closed turns the connection away; this Mac's own listener is known by its key and skipped
/// from then on. Gives up when the window's time (3 minutes) is over, or when macOS does not let
/// the app use the local network.
@MainActor
final class NearbySearch {
    /// How long to wait before trying the same Macs again.
    private static let pause: Duration = .seconds(2)

    private var found: [NWEndpoint] = []
    private var browseFailure: (any Error)?
    private var thisMac: Set<NWEndpoint> = []

    /// The first pairing that gets as far as its code; `attempt` pairs over one endpoint.
    func run(
        _ endpoints: AsyncThrowingStream<[NWEndpoint], any Error>, attempt: (NWEndpoint) async throws -> PairingCandidate
    ) async throws -> PairingCandidate {
        let deadline = ContinuousClock.now + .seconds(PeerLimits.pairingWindow)
        // Each change in what Bonjour sees, and each pause, starts a round.
        let (rounds, nextRound) = AsyncStream.makeStream(of: Void.self, bufferingPolicy: .bufferingNewest(1))
        let browsing = Task {
            do {
                for try await latest in endpoints {
                    found = latest
                    nextRound.yield()
                }
            } catch {
                browseFailure = error
                nextRound.yield()
            }
        }
        let pausing = Task {
            while (try? await Task.sleep(for: Self.pause)) != nil { nextRound.yield() }
        }
        defer {
            browsing.cancel()
            pausing.cancel()
        }
        for await _ in rounds {
            if let browseFailure { throw browseFailure }
            guard ContinuousClock.now < deadline else { throw PeerProblem.windowClosed }
            for endpoint in found where !thisMac.contains(endpoint) {
                do {
                    return try await attempt(endpoint)
                } catch PeerLinkError.ownDevice {
                    thisMac.insert(endpoint)
                } catch PeerLinkError.localNetworkDenied {
                    throw PeerLinkError.localNetworkDenied
                } catch {
                    // That Mac's window is closed, or it is not reachable: the next one.
                    try Task.checkCancellation()
                }
            }
        }
        throw CancellationError()
    }
}
