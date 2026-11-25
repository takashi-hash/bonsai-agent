import Foundation
import Testing
import ToolKit

/// Peer mode and where untrusted text came from, as every rule reads them: the other Mac's text in
/// the context means peer mode wherever it came from, and then it is what the cards name. The tools'
/// own tests enter peer mode one way only; both ways are checked here.
struct ToolCallContextTests {
    /// How the work runs: in a conversation in peer mode or not, and what came into the answer.
    static let rows: [(conversationInPeerMode: Bool, answerSaw: [UntrustedSource], peerMode: Bool, source: UntrustedSource?)] = [
        (false, [], false, nil),
        (false, [.webPage], false, .webPage),
        (false, [.otherMac], true, .otherMac),
        (false, [.webPage, .otherMac], true, .otherMac),
        (true, [], true, .otherMac),
        (true, [.webPage], true, .otherMac),
    ]

    @Test func theOtherMacsTextMeansPeerModeWhereverItCameFrom() {
        for row in Self.rows {
            let turn = TurnRecord()
            for source in row.answerSaw { turn.noteUntrustedText(from: source) }
            let seen = ToolCallContext.$conversation.withValue(ConversationScope(id: UUID(), peerMode: row.conversationInPeerMode)) {
                ToolCallContext.$turn.withValue(turn) { (ToolCallContext.peerMode, ToolCallContext.untrustedSource) }
            }
            #expect(seen.0 == row.peerMode && seen.1 == row.source, "\(row)")
        }
    }
}
