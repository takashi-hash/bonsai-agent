import Foundation
public import PeerLink
import ToolKit

/// The chat's way to ask the paired Macs (ChatModel): a message "@mac:<name> task" (PeerHandle)
/// does not go to the model; it becomes a request in the conversation (OutgoingRequests), shown as
/// the person's message and the request's card. The files dropped into the composer go along when
/// their paths are still in the message, as many as one message carries; there, the paths become
/// the files' names, as the other Mac sees them. It also gives the composer the handles to
/// complete. The agent asks through AgentAsking instead.
@MainActor
public final class PeerAsking {
    private let requests: OutgoingRequests
    private let peers: @MainActor () -> [PairedPeer]
    /// The files dropped into the composer, by the path the text shows (FileAttachments).
    private var attached: [String: URL] = [:]

    /// - peers: the paired Macs requests may go to (PeerService.peersToAsk).
    public init(requests: OutgoingRequests, peers: @escaping @MainActor () -> [PairedPeer]) {
        self.requests = requests
        self.peers = peers
    }

    var handles: [PeerHandle] {
        PeerHandle.handles(for: peers())
    }

    /// Files dropped or pasted into the composer, with their paths as its text shows them.
    func attach(_ files: [URL], shownAs paths: [String]) {
        for (file, path) in zip(files, paths) { attached[path] = file }
    }

    /// Takes a message for a Mac into the conversation's transcript, after the person's message:
    /// the request's card, or a notice when no paired Mac has that handle. False for any other
    /// message, which goes to the model.
    func take(_ message: String, in conversation: UUID, into transcript: inout ChatTranscript) -> Bool {
        switch PeerHandle.addressed(message, peers: peers()) {
        case nil:
            return false
        case .unknown(let handle):
            transcript.addNotice("「@\(handle)」に当たる Mac がありません。設定の「ほかの Mac とつなぐ」がオンのとき、@ を打つとペアリングした Mac が出ます")
        case .mac(let peer, let task):
            let sending = withNames(task)
            transcript.addAsked(requests.ask(task, sending: sending.text, files: sending.files, to: peer, in: conversation))
            if !sending.leftOver.isEmpty {
                transcript.addNotice("ファイルは 1 回に \(PeerLimits.filesPerMessage) 個まで送れます。送らなかったもの: \(sending.leftOver.joined(separator: "、"))")
            }
        }
        return true
    }

    /// The task as the other Mac gets it, and the files that go with it (MacTask, the rule ask_agent
    /// follows too): each attached path still in the task, as FileAttachments writes it (in quotes
    /// when it has spaces), becomes the file's name. The attached files that went are forgotten.
    private func withNames(_ task: String) -> MacTask {
        let paths = attached.map { (written: Self.written($0.key), file: $0.value) }
        let sending = MacTask(task, naming: paths, limit: PeerLimits.filesPerMessage)
        attached = attached.filter { !sending.files.contains($0.value) }
        return sending
    }

    /// A path as FileAttachments writes it: in quotes when it has spaces.
    private static func written(_ path: String) -> String {
        path.contains(where: \.isWhitespace) ? "\"\(path)\"" : path
    }
}
