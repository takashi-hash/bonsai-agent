import Foundation
import PeerLink
import Testing

@testable import AgentUI

/// What each thing that happens to a request does to its session on the asking Mac: the next
/// state, what goes to the other Mac, and whether the conversation turns to peer mode.
struct AskingEventTests {
    typealias State = AskingSession.State

    static let request = PeerSession.Outgoing(message: PeerMessage(.request(text: "まとめて")), files: [URL(filePath: "/work/資料.txt")])
    static let result = AskingSession.Ending.result(text: "できました", files: [URL(filePath: "/work/received/1/報告.txt")])
    static let ending = UUID()
    static let now = Date(timeIntervalSince1970: 1_800_000_000)

    /// A conversation that asked Mac B, its session in `state` (still sending its request while
    /// nothing was heard; a cancel waiting to go when `canceling`).
    static func record(_ state: State, canceling: Bool = false) -> ConversationRecord {
        let outgoing = state == .sending ? request : canceling ? .init(message: PeerMessage(.cancel), files: []) : nil
        var record = ConversationRecord()
        record.asked = [AskingSession(peerID: "mac-b", peerName: "Mac B", id: UUID(), task: "まとめて", sentAt: now, state: state, outgoing: outgoing)]
        return record
    }

    /// (from, event, to, what goes to the other Mac, peer mode)
    static let moves: [(State, AskingEvent, State, PeerMessage.Body?, Bool)] = [
        (.sending, .progressed(.submitted), .progressing(.submitted), nil, false),
        (.progressing(.submitted), .progressed(.working), .progressing(.working), nil, false),
        (.sending, .ended(result, id: ending), .ended(result), nil, true),
        (.progressing(.working), .ended(result, id: ending), .ended(result), nil, true),
        (.progressing(.working), .ended(.failure(.declined), id: ending), .ended(.failure(.declined)), nil, false),
        (.sending, .canceled, .ended(.failure(.canceled)), nil, false),
        (.progressing(.working), .canceled, .ended(.failure(.canceled)), .cancel, false),
    ]

    @Test(arguments: moves)
    func anEventMovesTheSessionAndSaysWhatGoes(_ from: State, _ event: AskingEvent, _ to: State, _ goes: PeerMessage.Body?, _ peerMode: Bool) {
        var record = Self.record(from)
        let id = record.asked[0].id

        #expect(event.apply(to: &record, session: id, at: Self.now))

        let session = record.asked[0]
        #expect(session.state == to)
        #expect(session.outgoing?.message.body == goes)
        #expect(record.peerMode == peerMode)
        if case .ended = to { #expect(session.endedAt == Self.now) }
        if case .ended(_, let message) = event { #expect(session.endingID == message) }
    }

    /// After the person canceled here: the cancel stops waiting once it went, and the other Mac's
    /// ending is only noted (so its copies are acked again), never kept.
    @Test func afterACancelOnlyTheCancelAndTheEndingsIdChange() {
        var record = Self.record(.ended(.failure(.canceled)), canceling: true)
        let id = record.asked[0].id

        #expect(AskingEvent.cancelSent.apply(to: &record, session: id, at: Self.now))
        #expect(AskingEvent.ended(Self.result, id: Self.ending).apply(to: &record, session: id, at: Self.now))

        #expect(record.asked[0].outgoing == nil && record.asked[0].endingID == Self.ending)
        #expect(record.asked[0].state == .ended(.failure(.canceled)) && !record.peerMode)
    }

    /// Once it ended with an ending kept, nothing else changes it; nor does a cancel that is not
    /// waiting to go.
    @Test(arguments: [
        (State.ended(result), AskingEvent.progressed(.working)),
        (.ended(result), .ended(.failure(.failed), id: UUID())),
        (.ended(result), .canceled),
        (.ended(result), .cancelSent),
        (.sending, .cancelSent),
    ])
    func anEventThatDoesNotApplyChangesNothing(_ from: State, _ event: AskingEvent) {
        var record = Self.record(from)
        record.asked[0].endingID = Self.ending
        let before = record

        #expect(!event.apply(to: &record, session: record.asked[0].id, at: Self.now))
        #expect(record == before)
    }
}
