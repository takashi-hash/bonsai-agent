import Foundation
import Testing

@testable import PeerLink

/// The in-memory channel behaves like the network one where the code above relies on it: frames
/// in order, each end knows the other's key, and closing either end ends both after what was sent.
struct InMemoryPeerChannelTests {
    @Test func framesArriveInOrderAndClosingEitherEndEndsBoth() async throws {
        let a = try TestMac("Mac A")
        let b = try TestMac("Mac B")
        let (fromA, fromB) = a.channel(to: b)
        #expect(fromA.remoteKey == b.key && fromB.remoteKey == a.key)

        try await fromA.send(Data("1".utf8))
        try await fromA.send(Data("2".utf8))
        fromA.close()

        #expect(try await fromB.receive() == Data("1".utf8))
        #expect(try await fromB.receive() == Data("2".utf8))
        #expect(try await fromB.receive() == nil)
        #expect(try await fromA.receive() == nil)
        await #expect(throws: PeerLinkError.closed) { try await fromB.send(Data("3".utf8)) }
    }
}
