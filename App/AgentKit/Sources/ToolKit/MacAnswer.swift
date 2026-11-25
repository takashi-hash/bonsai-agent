import Foundation

/// How a request to another Mac came out for the tool that waited for it (MacAsking.answer).
public enum MacAnswer: Sendable, Equatable {
    /// Why a request ended without a result: the other Mac sends only one of these, never a text.
    /// Codable by name, for a scenario's scripted Mac (EvalKit's MacReply).
    public enum Failure: String, Sendable, Equatable, Codable {
        /// Its person refused it, or stopped the run.
        case declined
        /// It already had as many requests from this Mac as it takes on.
        case busy
        /// Its person did not answer the return card in time.
        case timedOut
        /// This Mac's person canceled it on its card.
        case canceled
        /// The run failed there.
        case failed
    }

    /// How long a tool waits for the answer before it goes on without it.
    public static let longestWait: Duration = .seconds(600)

    /// The other Mac's reply, and where the files that came with it were saved.
    case result(String, files: [URL])
    case failure(Failure)
    /// Not over within the wait (or the wait was stopped): the request goes on.
    case stillRunning
}
