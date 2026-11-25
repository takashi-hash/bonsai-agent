import Foundation
import Network
import PeerLink
import Testing

@testable import AgentUI

/// Reaching a paired Mac: the endpoint that worked last first, then what Bonjour sees, passing the
/// endpoints where another Mac (or this one) answered.
@MainActor
struct PeerDialerTests {
    @Test func triesTheEndpointThatWorkedLastThenWhatBonjourSees() async throws {
        let studio = try TestMac("Studio")
        let (otherMac, thisMac, right) = (Self.endpoint(1), Self.endpoint(2), Self.endpoint(3))
        var tried: [NWEndpoint] = []
        let dialer = PeerDialer(
            peers: { [studio.asPeer] }, browse: { AsyncThrowingStream { $0.yield([otherMac, thisMac, right]) } },
            connect: { endpoint, _ in
                tried.append(endpoint)
                switch endpoint {
                case otherMac: throw PeerLinkError.unexpectedPeer
                case thisMac: throw PeerLinkError.ownDevice
                default: return InMemoryPeerChannel.pair(studio.key, studio.key).0
                }
            })

        let first = try await dialer.dial(studio.asPeer.deviceID)
        let second = try await dialer.dial(studio.asPeer.deviceID)

        #expect(first.peer.deviceID == studio.asPeer.deviceID && second.peer.deviceID == studio.asPeer.deviceID)
        #expect(tried == [otherMac, thisMac, right, right])
    }

    /// A Mac that is not paired (or before the switch was ever on) is not dialed at all.
    @Test func aMacThatIsNotPairedIsNotDialed() async throws {
        var tried = 0
        let dialer = PeerDialer(peers: { [] }, browse: { AsyncThrowingStream { $0.yield([Self.endpoint(1)]) } }) { _, _ in
            tried += 1
            throw PeerLinkError.closed
        }

        await #expect(throws: PeerLinkError.notPaired) { try await dialer.dial("mac-b") }
        #expect(tried == 0)
    }

    private static func endpoint(_ last: Int) -> NWEndpoint {
        .hostPort(host: NWEndpoint.Host("192.0.2.\(last)"), port: 52341)
    }
}
