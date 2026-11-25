import Foundation

/// The requests of removed conversations that the other Mac may still answer (ForgottenSession),
/// kept apart from the records until their answer is acked, and saved by the app through `onChange`
/// (ForgottenSessionStorage). OutgoingRequests adds them as a conversation is removed; RequestClient
/// opens them on each connection and drops each one once it acked its answer.
@MainActor
public final class ForgottenSessions {
    private(set) var all: [ForgottenSession] {
        didSet { onChange(all) }
    }

    private let onChange: @MainActor ([ForgottenSession]) -> Void

    /// - saved: the forgotten sessions the last run left.
    public init(_ saved: [ForgottenSession] = [], onChange: @escaping @MainActor ([ForgottenSession]) -> Void = { _ in }) {
        all = saved
        self.onChange = onChange
    }

    /// Keeps a session whose conversation is removed before the other Mac's answer came.
    func keep(_ session: AskingSession) {
        all.append(ForgottenSession(peerID: session.peerID, id: session.id))
    }

    /// The ids of the forgotten sessions with the Mac `deviceID`.
    func ids(with deviceID: String) -> [UUID] {
        all.filter { $0.peerID == deviceID }.map(\.id)
    }

    /// The other Mac's answer in a session was acked: a forgotten session needs nothing more.
    func acked(_ session: UUID, from deviceID: String) {
        all.removeAll { $0.id == session && $0.peerID == deviceID }
    }
}
