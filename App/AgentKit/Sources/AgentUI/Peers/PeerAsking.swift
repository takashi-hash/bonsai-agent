import Foundation
import PeerLink

/// The chat's way to ask the paired Macs (ChatModel): a message "@mac:<name> task" (PeerHandle)
/// does not go to the model; it becomes a request in the conversation (OutgoingRequests), shown as
/// the person's message and the request's card. The files dropped into the composer go along when
/// their paths are still in the message; there, the paths become the files' names, as the other
/// Mac sees them. It also gives the composer the handles to complete.
@MainActor
public final class PeerAsking {
    let requests: OutgoingRequests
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
            let (text, files) = withNames(task)
            transcript.addAsked(requests.ask(task, sending: text, files: files, to: peer, in: conversation))
        }
        return true
    }

    /// The task as the other Mac gets it, and the files that go with it: each attached path still
    /// in the task (quoted when it has spaces, as FileAttachments writes it) becomes the file's name.
    private func withNames(_ task: String) -> (text: String, files: [URL]) {
        let found = attached.compactMap { path, file -> (form: String, at: String.Index, file: URL)? in
            let form = Self.written(path)
            return task.range(of: form).map { (form, $0.lowerBound, file) }
        }
        var text = task
        for item in found.sorted(by: { $0.form.count > $1.form.count }) {
            text = text.replacingOccurrences(of: item.form, with: Self.written(item.file.lastPathComponent))
        }
        let sent = Set(found.map(\.file))
        attached = attached.filter { !sent.contains($0.value) }
        return (text, found.sorted { $0.at < $1.at }.map(\.file))
    }

    /// A path or name as FileAttachments writes it: in quotes when it has spaces.
    private static func written(_ path: String) -> String {
        path.contains(where: \.isWhitespace) ? "\"\(path)\"" : path
    }
}
