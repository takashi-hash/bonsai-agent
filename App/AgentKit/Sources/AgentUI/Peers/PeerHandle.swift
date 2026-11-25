import Foundation
import PeerLink
import ToolKit

/// How the person names a paired Mac in the composer ("@mac:Studio 資料をまとめて", "@mac:橋本の-MacBook-Air
/// …"), the same handle as the agent's (MacHandle): "@web" always means the agent and "@mac:…"
/// always a Mac, whatever either is called. The handles are made in the order the Macs were paired,
/// so Macs with the same name are told apart by "-2", "-3", …; case does not matter. The name the
/// person sees stays as it is.
struct PeerHandle: Equatable, Sendable {
    /// "mac:Studio"
    let text: String
    let peer: PairedPeer

    /// What a message names, when it starts with "@mac:" and has a task after the handle.
    enum Addressed: Equatable {
        case mac(PairedPeer, task: String)
        /// No paired Mac has this handle (one unpaired since, or mistyped).
        case unknown(String)
    }

    /// One handle for each paired Mac, in the order they were paired.
    static func handles(for peers: [PairedPeer]) -> [PeerHandle] {
        let paired = peers.sorted { ($0.pairedAt, $0.deviceID) < ($1.pairedAt, $1.deviceID) }
        return zip(paired, MacHandle.handles(for: paired.map(\.name))).map { PeerHandle(text: $1, peer: $0) }
    }

    static func addressed(_ message: String, peers: [PairedPeer]) -> Addressed? {
        let prefix = MacHandle.prefix
        guard message.first == "@", message.dropFirst().prefix(prefix.count).lowercased() == prefix else { return nil }
        let handle = message.dropFirst().prefix { !$0.isWhitespace }
        let task = message.dropFirst(1 + handle.count).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !task.isEmpty else { return nil }
        guard let match = handles(for: peers).first(where: { $0.text.caseInsensitiveCompare(handle) == .orderedSame }) else {
            return .unknown(String(handle))
        }
        return .mac(match.peer, task: task)
    }
}
