import Foundation

/// One message between two Macs. A request opens a session; everything after it in that session
/// (progress, the result or a failure, a cancel, acks) refers to the same session. Files travel with
/// a request or a result (PeerConnection.send). Resending a message keeps its id, so the other side
/// knows the copy (and at most acks it again). Codable so the app can keep the last message it sent
/// in a session and send it again after a restart; on the wire it has a form of its own (WireFormat).
public struct PeerMessage: Codable, Equatable, Sendable {
    public let id: UUID
    public let body: Body

    public init(id: UUID = UUID(), _ body: Body) {
        self.id = id
        self.body = body
    }

    public enum Body: Codable, Equatable, Sendable {
        /// The task, in the asking person's words.
        case request(text: String)
        /// Where the task stands, and nothing else (no text from the work).
        case progress(TaskState)
        /// The reply the answering person approved.
        case result(text: String)
        case failure(FailureReason)
        /// The asking side no longer wants the answer.
        case cancel
        /// The message with this id arrived and was kept.
        case ack(UUID)
    }

    /// A task's state while it runs, as A2A names them.
    public enum TaskState: String, Codable, Sendable {
        /// Waiting its turn for the model.
        case submitted
        case working
    }

    /// Why a request ended without a result. A fixed set, so no text from the other Mac comes with it.
    public enum FailureReason: String, Codable, Sendable {
        /// The answering person refused (on the request's card or on the reply's).
        case declined
        /// A card waited too long and was refused for the person.
        case timedOut
        /// Stopped after the asking side cancelled.
        case canceled
        /// Something went wrong on the answering Mac.
        case failed
        /// The answering Mac is already working on as many requests from this one as it takes on at once.
        case busy
    }
}
