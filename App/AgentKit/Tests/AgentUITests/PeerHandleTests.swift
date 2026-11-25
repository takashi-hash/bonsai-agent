import Foundation
import Testing

@testable import AgentUI
@testable import PeerLink

/// How the person names a paired Mac: its handle (MacHandle, whose rule MacHandleTests checks),
/// made in the order the Macs were paired, never an agent's name.
struct PeerHandleTests {
    static func peer(_ name: String, _ deviceID: String, pairedAt seconds: TimeInterval) throws -> PairedPeer {
        PairedPeer(deviceID: deviceID, name: name, key: try TestMac(name).key, pairedAt: Date(timeIntervalSince1970: seconds))
    }

    /// The same name again gets "-2", "-3" in the order the Macs were paired, not as they are listed.
    @Test func theHandlesFollowTheOrderOfPairing() throws {
        let peers = [try Self.peer("Mac Studio", "c", pairedAt: 3), try Self.peer("mac studio", "a", pairedAt: 1), try Self.peer("Mac Studio", "b", pairedAt: 2)]

        let handles = PeerHandle.handles(for: peers)

        #expect(handles.map(\.text) == ["mac:mac-studio", "mac:Mac-Studio-2", "mac:Mac-Studio-3"])
        #expect(handles.map(\.peer.deviceID) == ["a", "b", "c"])
    }

    /// "@mac:<handle> task" names that Mac (any case); a handle no paired Mac has is said to be
    /// unknown; without a task, or for an agent, it is not for a Mac.
    @Test func aMessageNamesAMacByItsHandle() throws {
        let studio = try Self.peer("Mac Studio", "a", pairedAt: 1)

        #expect(PeerHandle.addressed("@MAC:mac-studio  資料を\nまとめて ", peers: [studio]) == .mac(studio, task: "資料を\nまとめて"))
        #expect(PeerHandle.addressed("@mac:Nobody 資料", peers: [studio]) == .unknown("mac:Nobody"))
        #expect(PeerHandle.addressed("@mac:Mac-Studio", peers: [studio]) == nil)
        #expect(PeerHandle.addressed("@web 天気", peers: [studio]) == nil)
    }
}
