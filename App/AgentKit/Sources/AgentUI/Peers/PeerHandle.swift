import Foundation
import PeerLink
import ToolKit

/// How the person names a paired Mac in the composer: "mac:" and the Mac's name with its spaces
/// turned into "-" ("@mac:Studio 資料をまとめて", "@mac:橋本の-MacBook-Air …"). An agent's name is
/// lowercase letters, digits and "-" only, so a handle, with its ":", is never one: "@web" always
/// means the agent and "@mac:…" always a Mac, whatever either is called. Macs with the same name
/// are told apart by "-2", "-3", … in the order they were paired; case does not matter. The handle
/// is also model-visible text (ask_agent's menu, its results and errors) made from the other Mac's
/// own name, so it holds no "<" or ">" (they could spell a template token such as <|im_end|>) and
/// its ［ ］ are 〔 〕 (they could close one of the app's notes). The name the person sees stays as it is.
struct PeerHandle: Equatable, Sendable {
    static let prefix = "mac:"

    /// "mac:Studio"
    let text: String
    let peer: PairedPeer

    /// What a message names, when it starts with "@mac:" and has a task after the handle.
    enum Addressed: Equatable {
        case mac(PairedPeer, task: String)
        /// No paired Mac has this handle (one unpaired since, or mistyped).
        case unknown(String)
    }

    /// One handle for each paired Mac.
    static func handles(for peers: [PairedPeer]) -> [PeerHandle] {
        var taken: Set<String> = []
        return peers.sorted { ($0.pairedAt, $0.deviceID) < ($1.pairedAt, $1.deviceID) }.map { peer in
            let base = prefix + word(peer.name)
            var text = base
            var number = 2
            while taken.contains(text.lowercased()) {
                text = "\(base)-\(number)"
                number += 1
            }
            taken.insert(text.lowercased())
            return PeerHandle(text: text, peer: peer)
        }
    }

    static func addressed(_ message: String, peers: [PairedPeer]) -> Addressed? {
        guard message.first == "@", message.dropFirst().prefix(prefix.count).lowercased() == prefix else { return nil }
        let handle = message.dropFirst().prefix { !$0.isWhitespace }
        let task = message.dropFirst(1 + handle.count).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !task.isEmpty else { return nil }
        guard let match = handles(for: peers).first(where: { $0.text.caseInsensitiveCompare(handle) == .orderedSame }) else {
            return .unknown(String(handle))
        }
        return .mac(match.peer, task: task)
    }

    /// The name as one word: runs of spaces (and line breaks) become "-", control characters, "<"
    /// and ">" go, and ［ ］ become 〔 〕.
    private static func word(_ name: String) -> String {
        let kept = String(String.UnicodeScalarView(name.precomposedStringWithCanonicalMapping.unicodeScalars.filter {
            (!CharacterSet.controlCharacters.contains($0) || CharacterSet.whitespacesAndNewlines.contains($0)) && $0 != "<" && $0 != ">"
        }))
        let word = NoteBrackets.escaped(kept).split(whereSeparator: \.isWhitespace).joined(separator: "-")
        return word.isEmpty ? "Mac" : word
    }
}
