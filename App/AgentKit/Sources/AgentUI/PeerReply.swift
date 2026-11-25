import Foundation

/// What a request's run answered, for the return card: the reply as the transcript shows it (the
/// thinking already left out), the files the run left created or changed, and when the card
/// appeared, which its time limit counts from, also across a restart.
struct PeerReply: Codable, Equatable, Sendable {
    let text: String
    var files: [URL]
    let shownAt: Date
}
