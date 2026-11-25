import PeerLink
import ToolKit

extension MacAnswer.Failure {
    /// The reason the other Mac sent, as the tools and the notes say it (AskingNote).
    init(_ reason: PeerMessage.FailureReason) {
        self =
            switch reason {
            case .declined: .declined
            case .busy: .busy
            case .timedOut: .timedOut
            case .canceled: .canceled
            case .failed: .failed
            }
    }
}
